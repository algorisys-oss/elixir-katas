defmodule ElixirKatas.Katas do
  @moduledoc """
  The Katas context.
  """

  import Ecto.Query, warn: false
  alias ElixirKatas.Repo
  alias ElixirKatas.Katas.UserKata

  @doc """
  Whether `user` may edit and save kata source.

  A saved edit is compiled into a module on the server (see
  `ElixirKatas.Katas.DynamicCompiler`), so editing lets that person run any
  code on the server. Only allow people you would give shell access:

      # any logged-in user: only for a machine nobody else can reach
      config :elixir_katas, :source_editors, :all_users

      # these people, once they have confirmed their email
      config :elixir_katas, :source_editors, ["you@example.com"]

      # nobody (the default)
      config :elixir_katas, :source_editors, []

  In production the list comes from the `KATA_SOURCE_EDITORS` environment
  variable (comma-separated emails); see `config/runtime.exs`.
  """
  def can_edit_source?(nil), do: false

  def can_edit_source?(user) do
    case Application.get_env(:elixir_katas, :source_editors, []) do
      :all_users ->
        true

      emails when is_list(emails) ->
        # Confirmation proves the person owns the address; otherwise anyone
        # could register an allowlisted email before its owner does.
        user.confirmed_at != nil and String.downcase(user.email) in Enum.map(emails, &String.downcase/1)
    end
  end

  @doc """
  Gets a user's version of a kata.
  """
  def get_user_kata(user_id, kata_name) do
    Repo.get_by(UserKata, user_id: user_id, kata_name: kata_name)
  end

  @doc """
  Saves a user's version of a kata. Creates it if it doesn't exist.
  """
  def save_user_kata(user_id, kata_name, source_code) do
    case get_user_kata(user_id, kata_name) do
      nil ->
        %UserKata{}
        |> UserKata.changeset(%{user_id: user_id, kata_name: kata_name, source_code: source_code})
        |> Repo.insert()

      user_kata ->
        user_kata
        |> UserKata.changeset(%{source_code: source_code})
        |> Repo.update()
    end
  end

  @doc """
  Deletes a user's version of a kata (Revert).
  """
  def delete_user_kata(user_id, kata_name) do
    case get_user_kata(user_id, kata_name) do
      nil -> {:error, :not_found}
      user_kata -> Repo.delete(user_kata)
    end
  end
end
