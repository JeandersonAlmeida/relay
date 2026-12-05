defmodule Relay.TestHTTPClient do
  @moduledoc false

  @behaviour Relay.Delivery.HTTPClient

  @impl true
  def post(url, body, headers, opts) do
    if test_pid = Process.get(:relay_http_test_pid) do
      send(test_pid, {:http_request, url, body, headers, opts})
    end

    Process.get(:relay_http_test_response, {:error, :no_test_response})
  end
end
