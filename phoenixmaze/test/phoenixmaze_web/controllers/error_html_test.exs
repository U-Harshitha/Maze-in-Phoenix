defmodule PhoenixmazeWeb.ErrorHTMLTest do
  use PhoenixmazeWeb.ConnCase, async: true

  import Phoenix.Template

  test "renders a friendly 404 page" do
    html = render_to_string(PhoenixmazeWeb.ErrorHTML, "404", "html", [])
    assert html =~ "Not Found"
    assert html =~ "This corridor doesn&#39;t exist" or html =~ "This corridor doesn't exist"
    assert html =~ ~s(href="/maze")
  end

  test "renders a 500 page" do
    html = render_to_string(PhoenixmazeWeb.ErrorHTML, "500", "html", [])
    assert html =~ "Internal Server Error"
    assert html =~ "Something went wrong"
  end
end
