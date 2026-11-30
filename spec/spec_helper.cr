require "spec"
require "log/spec"
require "../src/debug"

Debug.configure do |settings|
  settings.location_detection = :compile
  settings.max_path_length = nil
end

# Strips ANSI escape sequences added by `Colorize`, which is enabled
# by default when running specs in a terminal.
def uncolorize(string : String) : String
  string.gsub(/\e\[[\d;]*m/, "")
end

macro assert_debug(exp, *, file = __FILE__, line = __LINE__)
  %ret = nil

  ::Log.capture(builder: ::Debug.log_builder) do |%logs|
    %ret, %value =
      debug!(__value__ = {{ exp }}),
      __value__

    case %value
    when Value     then %ret.should eq %value
    when Reference then %ret.should be %value
    end

    %ret.should be_a typeof(%value)

    if ::Debug::ACTIVE && ::Debug.enabled?
      %relative_path = Path[{{ file }}].relative_to(Dir.current).to_s

      %entry = %logs.check("whatever", &.nil?.!).entry?.should_not be_nil # here be dragons
      %entry.severity.should eq ::Log::Severity::Debug
      %message = uncolorize(%entry.message)
      %message.should contain "#{%relative_path}:{{ line }}"
      %message.should contain {{ exp.stringify }}
    else
      %logs.empty
    end
  end

  %ret
end
