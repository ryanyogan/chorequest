defmodule Chorequest.AI.ChoreAssistant do
  @moduledoc """
  AI assistant for chore-related features:
  - Suggesting age-appropriate chores
  - Generating kid-friendly instructions
  - Creating encouraging messages
  """

  alias Chorequest.AI.Anthropic

  @doc """
  Suggests age-appropriate chores for a child.
  Returns a list of chore suggestions with title, description, points, and emoji.
  """
  def suggest_chores(child_age, existing_chore_titles \\ []) do
    existing_list =
      if Enum.empty?(existing_chore_titles) do
        "none yet"
      else
        Enum.join(existing_chore_titles, ", ")
      end

    system = """
    You are a helpful family assistant that suggests age-appropriate chores for children.
    Always respond with valid JSON only, no markdown formatting.
    Suggest chores that are safe, educational, and build responsibility.
    """

    prompt = """
    Suggest 5 age-appropriate chores for a #{child_age}-year-old child.
    The family already has these chores: #{existing_list}

    Please suggest NEW chores that aren't already in the list.
    Consider the child's age for safety and difficulty.

    Respond with a JSON array of objects with these fields:
    - title: short chore name (max 30 chars)
    - description: brief description (max 100 chars)
    - points: suggested point value (5-50 based on difficulty)
    - emoji: a single emoji representing the chore

    Example response format:
    [
      {"title": "Make Bed", "description": "Pull up covers and arrange pillows neatly", "points": 10, "emoji": "🛏️"},
      {"title": "Feed Pet", "description": "Give food and fresh water to the family pet", "points": 15, "emoji": "🐕"}
    ]
    """

    messages = [%{role: "user", content: prompt}]

    case Anthropic.chat(messages, system: system) do
      {:ok, response} ->
        parse_chore_suggestions(response)

      {:error, :api_key_not_configured} ->
        {:ok, default_chore_suggestions(child_age)}

      error ->
        error
    end
  end

  @doc """
  Generates kid-friendly step-by-step instructions for a chore.
  """
  def generate_instructions(chore_title, child_age, child_name \\ "kiddo") do
    system = """
    You are a friendly, encouraging assistant helping children learn to do chores.
    Use simple language appropriate for the child's age.
    Be positive and make the instructions fun!
    Keep responses concise but helpful.
    """

    prompt = """
    Create step-by-step instructions for a #{child_age}-year-old named #{child_name} to complete this chore: "#{chore_title}"

    Guidelines:
    - Use simple, clear language appropriate for their age
    - Break it into 3-5 easy steps
    - Add encouraging words and fun elements
    - Use emojis to make it engaging
    - Start with a friendly greeting using their name

    Format the response as friendly, conversational text (not JSON).
    """

    messages = [%{role: "user", content: prompt}]

    case Anthropic.chat(messages, system: system) do
      {:ok, response} ->
        {:ok, response}

      {:error, :api_key_not_configured} ->
        {:ok, default_instructions(chore_title, child_name)}

      error ->
        error
    end
  end

  @doc """
  Generates an encouraging message for completing a chore.
  """
  def generate_encouragement(child_name, chore_title, points_earned) do
    system = """
    You are a cheerful, supportive assistant celebrating children's achievements.
    Keep messages short (2-3 sentences max), positive, and age-appropriate.
    Use emojis to make it fun!
    """

    prompt = """
    Create a short, encouraging celebration message for #{child_name} who just completed "#{chore_title}" and earned #{points_earned} points!
    Make it fun and celebratory. Use 1-2 emojis.
    """

    messages = [%{role: "user", content: prompt}]

    case Anthropic.chat(messages, system: system, max_tokens: 150) do
      {:ok, response} ->
        {:ok, response}

      {:error, :api_key_not_configured} ->
        {:ok, default_encouragement(child_name, points_earned)}

      error ->
        error
    end
  end

  # ============================================================================
  # Fallback defaults when API is not configured
  # ============================================================================

  defp parse_chore_suggestions(response) do
    # Try to extract JSON from the response
    response = String.trim(response)

    # Remove markdown code blocks if present
    response =
      response
      |> String.replace(~r/```json\n?/, "")
      |> String.replace(~r/```\n?/, "")
      |> String.trim()

    case Jason.decode(response) do
      {:ok, suggestions} when is_list(suggestions) ->
        {:ok, Enum.map(suggestions, &normalize_suggestion/1)}

      _ ->
        {:error, :parse_error}
    end
  end

  defp normalize_suggestion(suggestion) do
    %{
      title: Map.get(suggestion, "title", "Chore"),
      description: Map.get(suggestion, "description", ""),
      points: Map.get(suggestion, "points", 10),
      emoji: Map.get(suggestion, "emoji", "✨")
    }
  end

  defp default_chore_suggestions(age) when age < 6 do
    [
      %{title: "Put Toys Away", description: "Put toys back in the toy box", points: 10, emoji: "🧸"},
      %{title: "Make Bed", description: "Pull up the covers on your bed", points: 10, emoji: "🛏️"},
      %{title: "Put Clothes in Hamper", description: "Put dirty clothes in the laundry basket", points: 5, emoji: "👕"},
      %{title: "Help Set Table", description: "Put napkins and utensils on the table", points: 10, emoji: "🍽️"},
      %{title: "Water Plants", description: "Give the plants a drink of water", points: 10, emoji: "🌱"}
    ]
  end

  defp default_chore_suggestions(age) when age < 10 do
    [
      %{title: "Clean Room", description: "Tidy up your bedroom", points: 20, emoji: "🧹"},
      %{title: "Feed Pet", description: "Give food and water to the family pet", points: 15, emoji: "🐕"},
      %{title: "Empty Trash", description: "Take trash bags to the bin", points: 15, emoji: "🗑️"},
      %{title: "Fold Laundry", description: "Fold clean clothes neatly", points: 20, emoji: "👔"},
      %{title: "Vacuum Room", description: "Vacuum the floor in your room", points: 25, emoji: "🧹"}
    ]
  end

  defp default_chore_suggestions(_age) do
    [
      %{title: "Do Dishes", description: "Wash or load dishes in dishwasher", points: 25, emoji: "🍽️"},
      %{title: "Mow Lawn", description: "Mow the grass in the yard", points: 40, emoji: "🌿"},
      %{title: "Clean Bathroom", description: "Clean sink, toilet, and floor", points: 35, emoji: "🚿"},
      %{title: "Cook Simple Meal", description: "Prepare a simple meal for the family", points: 40, emoji: "🍳"},
      %{title: "Organize Closet", description: "Sort and organize your closet", points: 30, emoji: "👗"}
    ]
  end

  defp default_instructions(chore_title, child_name) do
    """
    Hey #{child_name}! 👋

    Ready to tackle "#{chore_title}"? You've got this! Here's how:

    Step 1: 🎯 Get ready!
    Take a deep breath and get any supplies you might need.

    Step 2: 💪 Start working!
    Take your time and do your best. It doesn't have to be perfect!

    Step 3: ✨ Finishing touches!
    Look around and make sure everything looks good.

    Step 4: 🎉 You did it!
    Great job! Don't forget to let a parent know you're done!

    Remember: Every time you help out, you're being an awesome team member! 🌟
    """
  end

  defp default_encouragement(child_name, points_earned) do
    messages = [
      "🎉 Amazing job, #{child_name}! You earned #{points_earned} points! Keep up the fantastic work!",
      "⭐ Wow, #{child_name}! #{points_earned} points coming your way! You're a superstar helper!",
      "🏆 #{child_name}, you rock! That's #{points_earned} more points in your account! Way to go!",
      "✨ Incredible work, #{child_name}! You just earned #{points_earned} points! You're crushing it!"
    ]

    Enum.random(messages)
  end
end
