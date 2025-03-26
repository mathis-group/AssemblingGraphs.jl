@static if isdefined(Base, :get_extension)
    Base.get_extension(@__MODULE__, :AnalysisExt)
end