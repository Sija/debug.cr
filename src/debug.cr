require "log"
require "colorize"

module Debug
  # :nodoc:
  CALLER_PATTERN = /caller:Array\(String\)/i

  # Whether `debug!` support was compiled in (`DEBUG=1` at compile time).
  ACTIVE = {{ env("DEBUG") == "1" }}

  # Explicitly enables or disables `debug!` output at runtime;
  # set to `nil` to fall back to checking the `DEBUG` ENV variable.
  class_setter enabled : Bool?

  def self.enabled? : Bool
    enabled = @@enabled
    enabled.nil? ? ENV["DEBUG"]? == "1" : enabled
  end

  # :nodoc:
  #
  # Same as `Log#trace`, `Log#debug`, etc., but with a given *severity*,
  # which can be passed as a runtime value as well.
  def self.emit(severity : Log::Severity, & : Log::Emitter -> Log::Entry) : Nil
    return if severity.none?

    logger = self.logger
    return unless logger.level <= severity
    return unless backend = logger.backend

    backend.dispatch yield Log::Emitter.new(logger.source, severity, nil)
  end

  # :nodoc:
  #
  # Writes *value* into *io* as-is, or — if it spans multiple lines —
  # starting on a new line, with every line indented.
  def self.write_indented(io : IO, value : String) : Nil
    unless value['\n']?
      io << value
      return
    end
    io << '\n'
    value.each_line(chomp: false) do |line|
      io << "  " << line
    end
  end

  # :nodoc:
  #
  # Writes *type* name into *io*, wrapped in parentheses — unless it's
  # a union type, which are already wrapped (i.e. `(String | Nil)`).
  def self.write_type(io : IO, type : String, color : Colorize::Color) : Nil
    if type.starts_with?('(') && type.ends_with?(')')
      io << ' ' << type.colorize(color)
    else
      io << " (" << type.colorize(color) << ')'
    end
  end

  macro log(*args,
            severity = :debug,
            progname = nil,
            backtrace_offset = 0,
            file = __FILE__,
            line = __LINE__)

    {% for arg in args %}
      {% if arg.is_a?(Splat) %}
        {% arg.raise "Splat arguments are not supported, pass the value as a whole: `debug!(#{arg.exp})`" %}
      {% end %}
    {% end %}

    {% unless args.empty? %}
      %arg_values = {
        {% for arg in args %}
          {{ arg }},
        {% end %}
      }

      {% if ::Debug::ACTIVE %}
        if ::Debug.enabled?
          %settings = ::Debug.settings
          %colors = %settings.colors
          %progname = ({{ progname }}).try(&.to_s)

          {% for arg, i in args %}
            ::Debug.emit({{ severity }}) do |%emitter|
              %exp, %val = {{ arg.stringify }}, %arg_values[{{ i }}]

              %ret = ::String.build do |%str|
                case %settings.location_detection
                when .compile?
                  %relative_path = ::Path[{{ file }}].relative_to(::Dir.current).to_s
                  if %max_path_length = %settings.max_path_length
                    %max_path_length = ::Math.max(%max_path_length, 0)
                    if %relative_path.size > %max_path_length
                      %relative_path = "…" +
                        %relative_path[(%relative_path.size - %max_path_length)..]
                    end
                  end
                  %str << "#{%relative_path}:{{ line }}"
                    .colorize(%colors[:path])

                  {% if @def %}
                    %str << {{ " (#{@def.name})" }}
                      .colorize(%colors[:method])
                  {% end %}
                  %str << " -- "

                when .runtime?
                  %caller_list = ::caller

                  if %caller_index = %caller_list.index(&.matches?(::Debug::CALLER_PATTERN))
                    %caller_list.shift(%caller_index + 1)
                  end

                  {% unless backtrace_offset.is_a?(NumberLiteral) && backtrace_offset <= 0 %}
                    if (%backtrace_offset = {{ backtrace_offset }}) > 0
                      %caller_list.shift(%backtrace_offset)
                    end
                  {% end %}

                  if %caller = %caller_list.first?
                    %str << %caller
                      .colorize(%colors[:method])
                    %str << " -- "
                  end
                end

                ::Debug.write_indented(%str, %exp.colorize(%colors[:expression]).to_s)

                %str << " = "
                  .colorize(%colors[:decorator])

                ::Debug.write_indented(%str, %val.to_debug)
                ::Debug.write_type(%str, typeof(%val).to_s, %colors[:type])
              end

              if %progname_value = %progname.presence
                %emitter.emit(%ret, progname: %progname_value)
              else
                %emitter.emit(%ret)
              end
            end
          {% end %}
        end
      {% end %}

      {% if args.size == 1 %}
        %arg_values.first
      {% else %}
        %arg_values
      {% end %}
    {% end %}
  end
end

require "./debug/**"
