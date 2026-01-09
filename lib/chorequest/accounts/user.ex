defmodule Chorequest.Accounts.User do
  use Ecto.Schema
  import Ecto.Changeset

  @roles ~w(parent kid)

  schema "users" do
    field :email, :string
    field :password, :string, virtual: true, redact: true
    field :hashed_password, :string, redact: true
    field :confirmed_at, :utc_datetime
    field :authenticated_at, :utc_datetime, virtual: true

    # ChoreQuest specific fields
    field :name, :string
    field :role, :string, default: "parent"
    field :avatar_emoji, :string, default: "👤"
    field :points, :integer, default: 0
    field :current_streak, :integer, default: 0
    field :calendar_token, :string

    belongs_to :family, Chorequest.Family.Family
    has_many :assigned_chores, Chorequest.Chores.Chore, foreign_key: :assigned_to_id
    has_many :created_chores, Chorequest.Chores.Chore, foreign_key: :created_by_id
    has_many :chore_completions, Chorequest.Chores.ChoreCompletion, foreign_key: :completed_by_id
    has_many :reward_claims, Chorequest.Rewards.RewardClaim, foreign_key: :claimed_by_id

    timestamps(type: :utc_datetime)
  end

  @doc """
  Returns all valid roles.
  """
  def roles, do: @roles

  @doc """
  Returns true if user is a parent.
  """
  def parent?(%__MODULE__{role: "parent"}), do: true
  def parent?(_), do: false

  @doc """
  Returns true if user is a kid.
  """
  def kid?(%__MODULE__{role: "kid"}), do: true
  def kid?(_), do: false

  @doc """
  A user changeset for registration.

  It requires the email and name to be set.
  """
  def registration_changeset(user, attrs, opts \\ []) do
    user
    |> cast(attrs, [:email, :password, :name, :role, :avatar_emoji])
    |> validate_required([:name])
    |> validate_inclusion(:role, @roles)
    |> validate_email(opts)
    |> validate_password(opts)
  end

  @doc """
  A user changeset for registering or changing the email.

  It requires the email to change otherwise an error is added.

  ## Options

    * `:validate_unique` - Set to false if you don't want to validate the
      uniqueness of the email, useful when displaying live validations.
      Defaults to `true`.
  """
  def email_changeset(user, attrs, opts \\ []) do
    user
    |> cast(attrs, [:email])
    |> validate_email(opts)
  end

  defp validate_email(changeset, opts) do
    changeset =
      changeset
      |> validate_required([:email])
      |> validate_format(:email, ~r/^[^@,;\s]+@[^@,;\s]+$/,
        message: "must have the @ sign and no spaces"
      )
      |> validate_length(:email, max: 160)

    if Keyword.get(opts, :validate_unique, true) do
      changeset
      |> unsafe_validate_unique(:email, Chorequest.Repo)
      |> unique_constraint(:email)
      |> validate_email_changed()
    else
      changeset
    end
  end

  defp validate_email_changed(changeset) do
    if get_field(changeset, :email) && get_change(changeset, :email) == nil do
      add_error(changeset, :email, "did not change")
    else
      changeset
    end
  end

  @doc """
  A user changeset for changing the password.

  It is important to validate the length of the password, as long passwords may
  be very expensive to hash for certain algorithms.

  ## Options

    * `:hash_password` - Hashes the password so it can be stored securely
      in the database and ensures the password field is cleared to prevent
      leaks in the logs. If password hashing is not needed and clearing the
      password field is not desired (like when using this changeset for
      validations on a LiveView form), this option can be set to `false`.
      Defaults to `true`.
  """
  def password_changeset(user, attrs, opts \\ []) do
    user
    |> cast(attrs, [:password])
    |> validate_confirmation(:password, message: "does not match password")
    |> validate_password(Keyword.put(opts, :require_password, true))
  end

  defp validate_password(changeset, opts) do
    changeset = changeset |> validate_length(:password, min: 12, max: 72)

    # Only require password if it's present in the changes or explicitly required
    if Keyword.get(opts, :require_password, false) or get_change(changeset, :password) do
      changeset
      |> validate_required([:password])
      |> maybe_hash_password(opts)
    else
      changeset
    end
  end

  defp maybe_hash_password(changeset, opts) do
    hash_password? = Keyword.get(opts, :hash_password, true)
    password = get_change(changeset, :password)

    if hash_password? && password && changeset.valid? do
      changeset
      |> validate_length(:password, max: 72, count: :bytes)
      |> put_change(:hashed_password, Bcrypt.hash_pwd_salt(password))
      |> delete_change(:password)
    else
      changeset
    end
  end

  @doc """
  A changeset for updating user profile (name, avatar).
  """
  def profile_changeset(user, attrs) do
    user
    |> cast(attrs, [:name, :avatar_emoji])
    |> validate_required([:name])
    |> validate_length(:name, min: 1, max: 50)
  end

  @doc """
  A changeset for updating points.
  """
  def points_changeset(user, attrs) do
    user
    |> cast(attrs, [:points, :current_streak])
    |> validate_number(:points, greater_than_or_equal_to: 0)
    |> validate_number(:current_streak, greater_than_or_equal_to: 0)
  end

  @doc """
  Confirms the account by setting `confirmed_at`.
  """
  def confirm_changeset(user) do
    now = DateTime.utc_now(:second)
    change(user, confirmed_at: now)
  end

  @doc """
  Verifies the password.

  If there is no user or the user doesn't have a password, we call
  `Bcrypt.no_user_verify/0` to avoid timing attacks.
  """
  def valid_password?(%Chorequest.Accounts.User{hashed_password: hashed_password}, password)
      when is_binary(hashed_password) and byte_size(password) > 0 do
    Bcrypt.verify_pass(password, hashed_password)
  end

  def valid_password?(_, _) do
    Bcrypt.no_user_verify()
    false
  end
end
