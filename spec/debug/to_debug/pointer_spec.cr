require "../../spec_helper"

describe Debug do
  context "Pointer#to_debug" do
    it "skips the value for null pointers" do
      Pointer(Int32).null.to_debug.should_not contain "value"
    end

    it "skips the value for Void pointers" do
      Pointer(Void).new(0x1234_u64).to_debug.should_not contain "value"
    end

    it "includes the value for non-null pointers" do
      value = 42
      pointerof(value).to_debug.should match /<value: .*42/
    end

    it "inspects the value" do
      value = "foo"
      pointerof(value).to_debug.should match /<value: .*"foo"/
    end
  end
end
