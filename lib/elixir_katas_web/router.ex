defmodule ElixirKatasWeb.Router do
  use ElixirKatasWeb, :router

  import ElixirKatasWeb.UserAuth

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {ElixirKatasWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers, %{
      "content-security-policy" => "frame-ancestors 'self' http://localhost:3000"
    }
    plug :delete_x_frame_options
    plug :put_cross_origin_isolation
    plug ElixirKatasWeb.Plugs.SkillzEngineDeepLink
    plug :fetch_current_scope_for_user
  end

  defp delete_x_frame_options(conn, _opts) do
    Plug.Conn.delete_resp_header(conn, "x-frame-options")
  end

  # Core Elixir katas evaluate code in the browser with Popcorn (BEAM in
  # WebAssembly), which needs SharedArrayBuffer and so a cross-origin
  # isolated page. Scoped to this track: require-corp blocks cross-origin
  # resources that do not opt in (CORS or Cross-Origin-Resource-Policy).
  defp put_cross_origin_isolation(%Plug.Conn{path_info: ["elixir-katas" | _]} = conn, _opts) do
    conn
    |> Plug.Conn.put_resp_header("cross-origin-opener-policy", "same-origin")
    |> Plug.Conn.put_resp_header("cross-origin-embedder-policy", "require-corp")
  end

  defp put_cross_origin_isolation(conn, _opts), do: conn

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", ElixirKatasWeb do
    pipe_through :browser

    get "/", PageController, :home
    get "/exports/csv", ExportController, :csv
    post "/exports/pdf", ExportController, :pdf
    
    live "/usecases", UseCasesIndexLive
    
    live_session :elixir_katas,
      layout: {ElixirKatasWeb.Layouts, :elixir_app},
      on_mount: [{ElixirKatasWeb.Hooks.KataSection, "Elixir"}, ElixirKatasWeb.Hooks.SkillzEngineBridge] do
      live "/elixir-katas", ElixirKatasIndexLive
      live "/elixir-katas/:slug", ElixirKataHostLive, :index
    end

    live_session :phoenix_katas,
      layout: {ElixirKatasWeb.Layouts, :phoenix_app},
      on_mount: [{ElixirKatasWeb.Hooks.KataSection, "Phoenix"}, ElixirKatasWeb.Hooks.SkillzEngineBridge] do
      live "/phoenix-katas", PhoenixKatasIndexLive
      live "/phoenix-katas/:slug", PhoenixKataHostLive, :index
    end

    live_session :phoenix_api_katas,
      layout: {ElixirKatasWeb.Layouts, :phoenix_api_app},
      on_mount: [{ElixirKatasWeb.Hooks.KataSection, "Phoenix API"}, ElixirKatasWeb.Hooks.SkillzEngineBridge] do
      live "/phoenix-api-katas", PhoenixApiKatasIndexLive
      live "/phoenix-api-katas/:slug", PhoenixApiKataHostLive, :index
    end

    live_session :default,
      layout: {ElixirKatasWeb.Layouts, :app},
      on_mount: [{ElixirKatasWeb.Hooks.KataSection, "LiveView"}, ElixirKatasWeb.Hooks.SkillzEngineBridge] do
      live "/liveview-katas", KatasIndexLive
      # Specific routes for katas with extra path segments
      live "/liveview-katas/42-path-params/:id", KataHostLive, :kata_42

      # Catch-all for all other katas
      live "/liveview-katas/01-hello-world", KataHostLive, :kata_01
      live "/liveview-katas/02-counter", KataHostLive, :kata_02
      live "/liveview-katas/:slug", KataHostLive, :index
    end
  end

  # Public, read-only list of katas for embedders (SkillzEngine). JSON, so the
  # :api pipeline: no session, CSRF or browser headers needed.
  scope "/", ElixirKatasWeb do
    pipe_through :api

    get "/kata-catalog.json", KataCatalogController, :index
  end

  # Enable LiveDashboard and Swoosh mailbox preview in development
  if Application.compile_env(:elixir_katas, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: ElixirKatasWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end

  ## Authentication routes

  scope "/", ElixirKatasWeb do
    pipe_through [:browser, :require_authenticated_user]

    live_session :use_cases,
      layout: {ElixirKatasWeb.Layouts, :use_case},
      root_layout: false,
      on_mount: [{ElixirKatasWeb.UserAuth, :require_authenticated}] do
      live "/usecases/tasky", TaskyLive.Index
    end

    live_session :require_authenticated_user,
      layout: {ElixirKatasWeb.Layouts, :app},
      on_mount: [{ElixirKatasWeb.UserAuth, :require_authenticated}] do
      live "/users/settings", UserLive.Settings, :edit
      live "/users/settings/confirm-email/:token", UserLive.Settings, :confirm_email
    end

    post "/users/update-password", UserSessionController, :update_password
  end

  scope "/", ElixirKatasWeb do
    pipe_through [:browser]

    live_session :current_user,
      layout: {ElixirKatasWeb.Layouts, :auth},
      on_mount: [{ElixirKatasWeb.UserAuth, :mount_current_scope}] do
      live "/users/register", UserLive.Registration, :new
      live "/users/log-in", UserLive.Login, :new
      live "/users/log-in/:token", UserLive.Confirmation, :new
    end

    post "/users/log-in", UserSessionController, :create
    delete "/users/log-out", UserSessionController, :delete
  end
end
