# `debug!(…)`

[![CI](https://github.com/Sija/debug.cr/actions/workflows/ci.yml/badge.svg)](https://github.com/Sija/debug.cr/actions/workflows/ci.yml) [![Releases](https://img.shields.io/github/release/Sija/debug.cr.svg)](https://github.com/Sija/debug.cr/releases) [![License](https://img.shields.io/github/license/Sija/debug.cr.svg)](https://github.com/Sija/debug.cr/blob/master/LICENSE)

*A macro for `puts`-style debugging fans.*

Debuggers are great. But sometimes you just don't have the time and nerve to set
up everything correctly and just want a quick way to inspect some values at runtime.

This project provides `debug!(…)` macro that can be used in all circumstances
where you would typically write `puts …` or `pp …`, but with a few extras.

## Features

 * Easy to read, colorized output
 * Prints file name, line number, function name and the original expression
 * Adds type information for the printed-out value
 * Specialized pretty-printers for selected classes and modules (like `Indexable`)
 * Can be used inside expressions

## Installation

Requires Crystal `0.36.0` or newer.

1. Add the dependency to your `shard.yml`:

   ```yaml
   dependencies:
     debug:
       github: Sija/debug.cr
   ```

2. Run `shards install`

3. Make sure you compile your program with ENV variable `DEBUG` set to `1`
  (for instance `DEBUG=1 shards build`). Otherwise all `debug!(…)` calls
  will become a no-op.

4. Once your program is compiled, you need to pass `DEBUG=1` again on the
  program start, in order to activate `debug!(…)` logging. Alternatively,
  you can call `Debug.enabled = true` within your code to achieve the same
  behaviour.

## Usage

```crystal
require "debug"

# You can use `debug!(...)` in expressions:
def factorial(n : Int)
  return debug!(1) if debug!(n <= 1)
  debug!(n * factorial(n - 1))
end

message = "hello"
debug!(message)

a = 2
b = debug!(3 * a) + 1

numbers = {b, 13, 42}
debug!(numbers)

debug!("this line is executed")

factorial(4)
```

The code above produces this output:

![debug!(…) macro output](https://i.imgur.com/tn0WnEL.png)

Passing multiple arguments logs each of them separately, and returns
them as a `Tuple`:

```crystal
a, b = debug!(1 + 2, "foo" * 2) # => {3, "foofoo"}
```

### Options

`debug!(…)` accepts a few optional named arguments:

```crystal
# Log with given severity (`:debug` by default), any `Log::Severity` value works
debug!(response, severity: :warn)

# Override `Debug::Logger.settings.progname` for this call
debug!(response, progname: "http")

# Skip N additional backtrace frames (with `location_detection = :runtime`),
# useful when calling `debug!(…)` from within a helper method
debug!(response, backtrace_offset: 1)
```

## Configuration

You can change the global defaults by calling `Debug.configure` with a block:

```crystal
Debug.configure do |settings|
  # How the location of the `debug!(…)` call is determined:
  # - `:compile` (default) - file path, line number and method name,
  #   known at compile time
  # - `:runtime` - first relevant backtrace frame, obtained via `caller`
  # - `:none` - location is not shown
  settings.location_detection = :runtime

  # Paths longer than that are truncated from the beginning (`…/foo.cr`),
  # set to `nil` to disable truncation (defaults to `30`)
  settings.max_path_length = 100

  settings.colors[:expression] = :magenta
  settings.colors[:value] = :yellow
end
```

There's also `Debug::Logger.configure` method which allows you to change
global defaults related to the logging itself.

```crystal
Debug::Logger.configure do |settings|
  settings.progname = "foo.cr"

  settings.show_severity = false
  settings.show_datetime = true
  settings.show_progname = true

  settings.colors[:datetime] = :dark_gray
  settings.colors[:progname] = :light_blue

  settings.severity_colors[:debug] = :cyan
  settings.severity_colors[:info] = :white

  # Entries with lower severity are skipped (defaults to `:trace`)
  settings.level = :info
end
```

`debug!(…)` uses its own `Log::Builder` (`Debug.log_builder`), independent
from the global `Log.builder`, so its output isn't affected by `Log.setup`.
In order to capture it in specs, pass it to `Log.capture`:

```crystal
require "log/spec"

Log.capture(builder: Debug.log_builder) do |logs|
  debug!(:foo)
  logs.check(:debug, /foo/)
end
```

## Customization

If you want `debug!(…)` to work for your custom class, you can simply override
`#to_debug(io)` method within your class.

```crystal
class Foo
  def to_debug(io) : Nil
    io << "Foo(@bar = " << @bar.to_s.colorize(:green) << ")"
  end
end
```

## Development

Run specs with:

```sh
crystal spec
DEBUG=1 crystal spec
```

The latter also verifies the generated output, since `debug!(…)` calls are
compiled in only when `DEBUG=1` is set at compile time.

Run the linter with:

```sh
ameba
```

## Contributing

1. Fork it (<https://github.com/Sija/debug.cr/fork>)
2. Create your feature branch (`git checkout -b my-new-feature`)
3. Commit your changes (`git commit -am 'Add some feature'`)
4. Push to the branch (`git push origin my-new-feature`)
5. Create a new Pull Request

## Contributors

- [@Sija](https://github.com/Sija) Sijawusz Pur Rahnama - creator, maintainer
