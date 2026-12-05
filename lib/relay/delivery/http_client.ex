defmodule Relay.Delivery.HTTPClient do
  @moduledoc "HTTP boundary used by delivery workers."

  @callback post(String.t(), binary(), [{String.t(), String.t()}], keyword()) ::
              {:ok, Req.Response.t()} | {:error, Exception.t() | term()}

  @spec post(String.t(), binary(), [{String.t(), String.t()}], keyword()) ::
          {:ok, Req.Response.t()} | {:error, Exception.t() | term()}
  def post(url, body, headers, opts) do
    Req.post(url,
      body: body,
      headers: headers,
      receive_timeout: Keyword.get(opts, :timeout, 5_000),
      retry: false
    )
  end
end
