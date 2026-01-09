defmodule Chorequest.Notifications.PushSubscription do
  use Ecto.Schema
  import Ecto.Changeset

  alias Chorequest.Accounts.User

  schema "push_subscriptions" do
    field :endpoint, :string
    field :p256dh, :string
    field :auth, :string
    field :device_name, :string
    field :active, :boolean, default: true

    belongs_to :user, User

    timestamps()
  end

  def changeset(subscription, attrs) do
    subscription
    |> cast(attrs, [:endpoint, :p256dh, :auth, :device_name, :user_id, :active])
    |> validate_required([:endpoint, :p256dh, :auth, :user_id])
    |> unique_constraint(:endpoint)
    |> foreign_key_constraint(:user_id)
  end
end
