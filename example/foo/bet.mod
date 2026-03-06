pkg     :: @package("github.com/example/foo")
version :: @version("0.12.0")
bar     :: @require("github.com/example/bar")

pkg.require.add(bar)
