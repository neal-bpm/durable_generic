defmodule DurableGenericWeb.PageController do
  use DurableGenericWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
