require "./spec_helper"
require "./debug/**"

class Foo
end

module ShadowedConstants
  class String; end

  class Path; end

  class Dir; end

  module Math; end

  def self.debug(value)
    debug!(value)
  end
end

module Bar
end

enum Baz
  One
  Two
  Three
end

ENV_DEBUG_KEY = "DEBUG"

describe Debug do
  describe ".enabled?" do
    it "should be true when ENV debug key is set to '1'" do
      previous_env = ENV[ENV_DEBUG_KEY]?
      begin
        ENV[ENV_DEBUG_KEY] = "1"
        Debug.enabled?.should be_true
      ensure
        ENV[ENV_DEBUG_KEY] = previous_env
      end
    end

    it "should be false when ENV debug key is set to value other than '1'" do
      previous_env = ENV[ENV_DEBUG_KEY]?
      begin
        ENV[ENV_DEBUG_KEY] = "10"
        Debug.enabled?.should be_false
      ensure
        ENV[ENV_DEBUG_KEY] = previous_env
      end
    end

    it "should be false when ENV debug key is unset" do
      previous_env = ENV.delete(ENV_DEBUG_KEY)
      begin
        Debug.enabled?.should be_false
      ensure
        ENV[ENV_DEBUG_KEY] = previous_env
      end
    end

    it "setting explicit (non-nil) value should have priority over ENV" do
      previous_env = ENV.delete(ENV_DEBUG_KEY)
      begin
        Debug.enabled = true
        Debug.enabled?.should be_true
      ensure
        ENV[ENV_DEBUG_KEY] = previous_env
        Debug.enabled = nil
      end
    end
  end

  it "passes :severity as Log::Entry#severity" do
    next unless Debug.enabled?

    ::Log.capture(builder: ::Debug.log_builder) do |logs|
      debug!("foo")
      debug!("bar", severity: :trace)
      debug!("baz", severity: :info)

      logs.check :debug, /foo/
      logs.next :trace, /bar/
      logs.next :info, /baz/
    end
  end

  it "does not emit entries through the global Log.builder" do
    ::Log.capture do |logs|
      debug!("foo", severity: :info)
      logs.empty
    end
  end

  it "accepts :severity as Log::Severity and as runtime value" do
    next unless Debug.enabled?

    ::Log.capture(builder: ::Debug.log_builder) do |logs|
      severity = Log::Severity::Warn

      debug!("foo", severity: Log::Severity::Info)
      debug!("bar", severity: severity)

      logs.check :info, /foo/
      logs.next :warn, /bar/
    end
  end

  it "skips entries with :none severity" do
    ::Log.capture(builder: ::Debug.log_builder) do |logs|
      debug!("foo", severity: :none).should eq("foo")
      logs.empty
    end
  end

  it "respects the logger level" do
    next unless Debug.enabled?

    previous_level = Debug.logger.level
    begin
      Debug.logger.level = :info

      ::Log.capture(builder: ::Debug.log_builder) do |logs|
        debug!("foo")
        debug!("bar", severity: :warn)

        logs.next :warn, /bar/
        logs.empty
      end
    ensure
      Debug.logger.level = previous_level
    end
  end

  it "evaluates :progname once per call" do
    next unless Debug.enabled?

    ::Log.capture(builder: ::Debug.log_builder) do |logs|
      i = 0
      debug!(1, 2, progname: (i += 1).to_s) # ameba:disable Lint/AssignmentInCallArgument

      if Debug::ACTIVE
        i.should eq(1)
        logs.check(:debug, /1/).entry.data[:progname]?.should eq("1")
        logs.next(:debug, /2/).entry.data[:progname]?.should eq("1")
      end
    end
  end

  it "accepts non-String :progname values" do
    next unless Debug.enabled?

    ::Log.capture(builder: ::Debug.log_builder) do |logs|
      debug!("foo", progname: :bar)

      if Debug::ACTIVE
        logs.check(:debug, /foo/).entry.data[:progname]?.should eq("bar")
      end
    end
  end

  it "passes :progname into Log::Entry#data" do
    next unless Debug.enabled?

    ::Log.capture(builder: ::Debug.log_builder) do |logs|
      debug!("foo", progname: "bar.cr")

      logs.check :debug, /foo/

      entry = logs.entry?.should_not be_nil
      entry.data[:progname]?.should eq("bar.cr")
    end
  end

  it "accepts keyword arguments without positional ones" do
    debug!(severity: :info).should be_nil
  end

  context "with :backtrace_offset argument" do
    it "accepts non-literal values" do
      previous_value = Debug.settings.location_detection
      begin
        Debug.settings.location_detection = :runtime

        ::Log.capture(builder: ::Debug.log_builder) do |logs|
          offset = 0
          debug!("foo", backtrace_offset: offset).should eq("foo")

          if Debug::ACTIVE && Debug.enabled?
            logs.check :debug, /foo/
          end
        end
      ensure
        Debug.settings.location_detection = previous_value
      end
    end
  end

  context "with :runtime location detection" do
    it "isn't affected by local variables named `caller`" do
      previous_value = Debug.settings.location_detection
      begin
        Debug.settings.location_detection = :runtime

        ::Log.capture(builder: ::Debug.log_builder) do |logs|
          caller = "foo"
          debug!(caller).should eq("foo")

          if Debug::ACTIVE && Debug.enabled?
            entry = logs.check(:debug, /caller/).entry
            uncolorize(entry.message).should contain %(caller = "foo")
          end
        end
      ensure
        Debug.settings.location_detection = previous_value
      end
    end
  end

  context "with :max_path_length setting" do
    {% for value in [0, -3] %}
      it "truncates the whole path when set to {{ value }}" do
        next unless Debug::ACTIVE && Debug.enabled?

        previous_value = Debug.settings.max_path_length
        begin
          Debug.settings.max_path_length = {{ value }}

          ::Log.capture(builder: ::Debug.log_builder) do |logs|
            debug!("foo")

            entry = logs.check(:debug, /foo/).entry?.should_not be_nil
            message = uncolorize(entry.message)
            message.should contain "…:"
            message.should_not contain "spec"
          end
        ensure
          Debug.settings.max_path_length = previous_value
        end
      end
    {% end %}

    it "keeps the last N characters of the path" do
      next unless Debug::ACTIVE && Debug.enabled?

      previous_value = Debug.settings.max_path_length
      begin
        Debug.settings.max_path_length = 8

        ::Log.capture(builder: ::Debug.log_builder) do |logs|
          debug!("foo")

          entry = logs.check(:debug, /foo/).entry?.should_not be_nil
          uncolorize(entry.message).should contain "…_spec.cr:"
        end
      ensure
        Debug.settings.max_path_length = previous_value
      end
    end
  end

  it "indents all lines of multi-line values equally" do
    next unless Debug.enabled?

    ::Log.capture(builder: ::Debug.log_builder) do |logs|
      debug!(Array.new(10) { |i| "a long string number #{i}" })

      entry = logs.check(:debug, /a long string/).entry?.should_not be_nil
      value_lines = uncolorize(entry.message).lines[1..]
      value_lines.size.should be > 1
      value_lines.first.should start_with "  [\""
      value_lines[1..].each(&.should(start_with "   \""))
    end
  end

  it "indents all lines of multi-line expressions equally" do
    next unless Debug.enabled?

    ::Log.capture(builder: ::Debug.log_builder) do |logs|
      debug!([1, 2].map do |x|
        x * 2
      end)

      entry = logs.check(:debug, /map/).entry?.should_not be_nil
      uncolorize(entry.message).lines[1..].should eq [
        "  [1, 2].map do |x|",
        "    x * 2",
        "  end = [2, 4] <size: 2> (Array(Int32))",
      ]
    end
  end

  it "doesn't double the parentheses around union types" do
    next unless Debug.enabled?

    ::Log.capture(builder: ::Debug.log_builder) do |logs|
      value = "foo".as(String?)
      debug!(value)

      entry = logs.check(:debug, /value/).entry?.should_not be_nil
      uncolorize(entry.message).should end_with %("foo" (String | Nil))
    end
  end

  it "isn't affected by constants defined in the caller's namespace" do
    ShadowedConstants.debug(:foo).should eq(:foo)
  end

  context "with literals" do
    it "works with Nil" do
      assert_debug nil
    end

    it "works with Int" do
      assert_debug 1
      assert_debug 1_u64
    end

    it "works with Float" do
      assert_debug 1.23
      assert_debug 1.23_f32
    end

    it "works with Bool" do
      assert_debug true
      assert_debug false
    end

    it "works with Char" do
      assert_debug '.'
      assert_debug '…'
    end

    it "works with String" do
      assert_debug "foo"
    end
  end

  context "with containers" do
    it "works with Tuple" do
      assert_debug({1, 2, 3})
    end

    it "works with Array" do
      assert_debug [1, 2, 3]
    end

    it "works with Set" do
      assert_debug Set{1, 2, 3}
    end
  end

  context "with Iterable-s" do
    it "works with Range" do
      assert_debug(0..10)
      assert_debug(0..)
      assert_debug(..10)
      assert_debug(..)
    end
  end

  context "with expressions" do
    it do
      assert_debug(1 + 2).should eq(3)
      assert_debug("foo" + "bar").should eq("foobar")
    end
  end

  context "with side-effects" do
    it do
      i = 1
      assert_debug(i += 1) # ameba:disable Lint/AssignmentInCallArgument
      i.should eq(2)
    end

    it do
      arr = [:foo]
      assert_debug(arr << :bar)
      arr.should eq([:foo, :bar])
    end
  end

  context "with user defined classes" do
    it "works for classes" do
      assert_debug Foo
    end

    it "works for objects" do
      assert_debug Foo.new
    end

    it "works for modules" do
      assert_debug Bar
    end

    it "works for enums" do
      assert_debug Baz
      assert_debug Baz::One
    end
  end
end
