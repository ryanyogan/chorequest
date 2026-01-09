defmodule ChorequestWeb.CalendarFeedController do
  use ChorequestWeb, :controller

  alias Chorequest.{Accounts, Chores}

  @doc """
  Serves an iCalendar feed for a user's chores.
  Supports subscription by Google Calendar, Apple Calendar, and other iCal clients.
  """
  def show(conn, %{"token" => token}) do
    case Accounts.get_user_by_calendar_token(token) do
      nil ->
        conn
        |> put_status(:not_found)
        |> text("Calendar not found")

      user ->
        ical_content = generate_ical(user)

        conn
        |> put_resp_content_type("text/calendar")
        |> put_resp_header("content-disposition", "attachment; filename=\"chorequest.ics\"")
        |> put_resp_header("cache-control", "no-cache, no-store, must-revalidate")
        |> put_resp_header("pragma", "no-cache")
        |> put_resp_header("expires", "0")
        |> text(ical_content)
    end
  end

  defp generate_ical(user) do
    # Get chores for the user (assigned chores and upcoming ones)
    chores = get_user_chores(user)

    events = Enum.map(chores, &chore_to_vevent(&1, user))

    """
    BEGIN:VCALENDAR
    VERSION:2.0
    PRODID:-//ChoreQuest//ChoreQuest Calendar//EN
    CALSCALE:GREGORIAN
    METHOD:PUBLISH
    X-WR-CALNAME:ChoreQuest - #{user.name}'s Chores
    X-WR-CALDESC:Chores and tasks from ChoreQuest
    #{Enum.join(events, "\n")}
    END:VCALENDAR
    """
    |> String.trim()
  end

  defp get_user_chores(user) do
    # Get all assigned chores with due dates
    # Include both active and completed to show history
    Chores.list_user_chores(user.id)
    |> Enum.filter(fn chore -> chore.due_date != nil end)
  end

  defp chore_to_vevent(chore, _user) do
    uid = "chore-#{chore.id}@chorequest.app"
    dtstamp = format_datetime(DateTime.utc_now())
    dtstart = format_datetime(chore.due_date)
    dtend = format_datetime(DateTime.add(chore.due_date, 3600, :second))
    created = format_datetime(chore.inserted_at)
    modified = format_datetime(chore.updated_at)

    status =
      case chore.status do
        "approved" -> "COMPLETED"
        "completed" -> "NEEDS-ACTION"
        _ -> "NEEDS-ACTION"
      end

    summary = escape_ical_text("#{chore.emoji} #{chore.title}")
    description = escape_ical_text(build_description(chore))

    """
    BEGIN:VEVENT
    UID:#{uid}
    DTSTAMP:#{dtstamp}
    DTSTART:#{dtstart}
    DTEND:#{dtend}
    CREATED:#{created}
    LAST-MODIFIED:#{modified}
    SUMMARY:#{summary}
    DESCRIPTION:#{description}
    STATUS:#{status}
    CATEGORIES:ChoreQuest
    END:VEVENT
    """
    |> String.trim()
  end

  defp build_description(chore) do
    parts = ["Points: #{chore.points}"]

    parts =
      if chore.description && chore.description != "" do
        parts ++ [chore.description]
      else
        parts
      end

    parts =
      if chore.recurring != "none" do
        parts ++ ["Recurring: #{chore.recurring}"]
      else
        parts
      end

    Enum.join(parts, "\\n")
  end

  defp format_datetime(nil), do: format_datetime(DateTime.utc_now())

  defp format_datetime(%DateTime{} = dt) do
    dt
    |> DateTime.truncate(:second)
    |> Calendar.strftime("%Y%m%dT%H%M%SZ")
  end

  defp escape_ical_text(nil), do: ""

  defp escape_ical_text(text) do
    text
    |> String.replace("\\", "\\\\")
    |> String.replace(",", "\\,")
    |> String.replace(";", "\\;")
    |> String.replace("\n", "\\n")
    |> String.replace("\r", "")
  end
end
