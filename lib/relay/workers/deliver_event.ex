defmodule Relay.Workers.DeliverEvent do
  @moduledoc "Delivers one event and records its attempt and outcome."

  use Oban.Worker,
    queue: :default,
    max_attempts: 8

  import Ecto.Query

  alias Relay.Delivery.HTTPClient
  alias Relay.Destinations.Destination
  alias Relay.Events.DeliveryAttempt
  alias Relay.Events.Event
  alias Relay.Repo

  @timeout 5_000
  @max_response_body_bytes 1_024

  @impl Oban.Worker
  def perform(%Oban.Job{args: %{"event_id" => event_id}, attempt: attempt}) do
    with %Event{} = event <- Repo.get(Event, event_id),
         %Destination{} = destination <- active_destination(event),
         {:ok, response} <- deliver(destination, event) do
      record_success(event, destination, attempt, response)
    else
      nil -> mark_dead(event_id, "destination_inactive")
      {:error, reason} -> record_failure(event_id, attempt, reason)
    end
  end

  @impl Oban.Worker
  def backoff(%Oban.Job{attempt: attempt}) do
    delay = min(Integer.pow(2, max(attempt - 1, 0)), 60)
    :rand.uniform(delay + 1) - 1
  end

  @impl Oban.Worker
  def timeout(_job), do: @timeout

  defp active_destination(%Event{source_id: source_id}) do
    Repo.one(
      from destination in Destination,
        where: destination.source_id == ^source_id and destination.active
    )
  end

  defp deliver(destination, event) do
    headers = Enum.map(event.headers || %{}, fn {key, value} -> {key, value} end)

    case http_client().post(destination.url, event.body, headers, timeout: @timeout) do
      {:ok, %Req.Response{status: status} = response} when status in 200..299 ->
        {:ok, response}

      {:ok, %Req.Response{status: status} = response} ->
        {:error, {:http, status, response}}

      {:error, reason} ->
        {:error, {:network, reason}}
    end
  end

  defp record_success(event, destination, attempt, response) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    Repo.transaction(fn ->
      insert_attempt!(event, destination, attempt, :succeeded, response, now)

      event
      |> Ecto.Changeset.change(status: :delivered, delivered_at: now, last_error: nil)
      |> Repo.update!()
    end)

    :ok
  end

  defp record_failure(event_id, attempt, reason) do
    event = Repo.get!(Event, event_id)
    destination = active_destination(event)
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    status = if retryable?(reason) and attempt < 8, do: :failed, else: :dead
    error = format_error(reason)

    Repo.transaction(fn ->
      insert_attempt!(event, destination, attempt, :failed, reason_response(reason), now, error)

      event
      |> Ecto.Changeset.change(status: status, last_error: error)
      |> Repo.update!()
    end)

    if status == :dead, do: :ok, else: {:error, error}
  end

  defp mark_dead(event_id, error) do
    case Repo.get(Event, event_id) do
      nil ->
        :ok

      event ->
        event
        |> Ecto.Changeset.change(status: :dead, last_error: error)
        |> Repo.update!()

        :ok
    end
  end

  defp insert_attempt!(event, destination, attempt, status, response, now, error \\ nil) do
    attrs = %{
      event_id: event.id,
      destination_id: destination.id,
      attempt_number: attempt,
      response_status: response_status(response),
      response_body: response_body(response),
      error: error,
      started_at: now,
      finished_at: now
    }

    %DeliveryAttempt{}
    |> DeliveryAttempt.changeset(attrs)
    |> Ecto.Changeset.change(status: status)
    |> Repo.insert!()
  end

  defp reason_response({:http, _status, response}), do: response
  defp reason_response(_reason), do: nil

  defp response_status(%Req.Response{status: status}), do: status
  defp response_status(_response), do: nil

  defp response_body(%Req.Response{body: body}) when is_binary(body) do
    binary_part(body, 0, min(byte_size(body), @max_response_body_bytes))
  end

  defp response_body(_response), do: nil

  defp format_error({:http, status, _response}), do: "http_#{status}"
  defp format_error({:network, reason}), do: "network_error: #{inspect(reason)}"

  defp retryable?({:network, _reason}), do: true
  defp retryable?({:http, status, _response}), do: status == 408 or status == 429 or status >= 500
  defp retryable?(_reason), do: false

  defp http_client do
    Application.get_env(:relay, :http_client, HTTPClient)
  end
end
