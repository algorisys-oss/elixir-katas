defmodule ElixirKatasWeb.Hooks.SkillzEngineBridge do
  @moduledoc """
  on_mount hook for every kata live_session. When the page is embedded in
  SkillzEngine (the JS bridge sends `se_*` connect params), it loads the
  learner's completed katas and handles the bridge's events:

    * `"se_navigate"` - SkillzEngine asked to open another kata
      (`NAVIGATE_TO_KATA` message). Navigates to the kata's page; across
      live_sessions this becomes a full page load.
    * `"sync_remote_progress"` - SkillzEngine sent the completed katas
      (`KATA_PROGRESS_DATA` message).
  """
  import Phoenix.Component, only: [assign: 3]

  alias ElixirKatasWeb.KataCatalog

  def on_mount(:default, _params, _session, socket) do
    socket =
      if Phoenix.LiveView.connected?(socket) do
        conn_params = Phoenix.LiveView.get_connect_params(socket) || %{}
        se_api = Map.get(conn_params, "se_api")
        se_token = Map.get(conn_params, "se_token")
        se_path = Map.get(conn_params, "se_path")

        completed =
          ElixirKatasWeb.SkillzEngineBridge.fetch_completed_katas(se_api, se_token, se_path)

        socket
        |> assign(:se_api, se_api)
        |> assign(:se_token, se_token)
        |> assign(:se_path, se_path)
        |> assign(:completed_katas, MapSet.new(completed))
      else
        socket
        |> assign(:se_api, nil)
        |> assign(:se_token, nil)
        |> assign(:se_path, nil)
        |> assign(:completed_katas, MapSet.new())
      end

    {:cont,
     Phoenix.LiveView.attach_hook(
       socket,
       :skillzengine_bridge,
       :handle_event,
       &handle_bridge_event/3
     )}
  end

  defp handle_bridge_event("se_navigate", %{"kata_id" => kata_id}, socket) do
    case KataCatalog.find(kata_id) do
      %{path: path} -> {:halt, Phoenix.LiveView.push_navigate(socket, to: path)}
      nil -> {:halt, socket}
    end
  end

  defp handle_bridge_event("sync_remote_progress", %{"completed_katas" => completed}, socket)
       when is_list(completed) do
    completed = for id <- completed, is_binary(id), do: id
    {:halt, assign(socket, :completed_katas, MapSet.new(completed))}
  end

  defp handle_bridge_event(_event, _params, socket), do: {:cont, socket}
end
