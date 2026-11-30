module Debug
  module KernelExtension
    macro debug!(*args, **kwargs)
      ::Debug.log({{ args.splat(", ") }}{{ kwargs.double_splat }})
    end
  end
end

include Debug::KernelExtension
