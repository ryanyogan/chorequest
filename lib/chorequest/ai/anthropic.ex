defmodule Chorequest.AI.Anthropic do
  @moduledoc """
  Anthropic API client for Claude integration.
  """

  @api_url "https://api.anthropic.com/v1/messages"
  @model "claude-sonnet-4-20250514"
  @max_tokens 1024

  @doc """
  Sends a message to Claude and returns the response.
  """
  def chat(messages, opts \\ []) do
    api_key = Application.get_env(:chorequest, :anthropic_api_key)

    if is_nil(api_key) or api_key == "" do
      {:error, :api_key_not_configured}
    else
      system = Keyword.get(opts, :system)
      max_tokens = Keyword.get(opts, :max_tokens, @max_tokens)

      body =
        %{
          model: @model,
          max_tokens: max_tokens,
          messages: messages
        }
        |> maybe_add_system(system)

      headers = [
        {"content-type", "application/json"},
        {"x-api-key", api_key},
        {"anthropic-version", "2023-06-01"}
      ]

      case Req.post(@api_url, json: body, headers: headers, receive_timeout: 60_000) do
        {:ok, %{status: 200, body: body}} ->
          extract_response(body)

        {:ok, %{status: status, body: body}} ->
          {:error, %{status: status, body: body}}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  defp maybe_add_system(body, nil), do: body
  defp maybe_add_system(body, system), do: Map.put(body, :system, system)

  defp extract_response(%{"content" => [%{"type" => "text", "text" => text} | _]}) do
    {:ok, text}
  end

  defp extract_response(body) do
    {:error, {:unexpected_response, body}}
  end
end
