using Documenter, AssemblingGraphs

# Set up for docstrings
DocMeta.setdocmeta!(
    AssemblingGraphs, 
    :DocTestSetup, 
    :(begin
        using AssemblingGraphs
        using Random
        using Graphs
        using StatsBase
        using Combinatorics
    end),
    recursive=true
)

makedocs(
    sitename = "AssemblingGraphs",
    modules = [AssemblingGraphs],
    format = Documenter.HTML(),
    checkdocs = :exports,
    # doctest = :only,  # Only run doctests
    # setup = quote     # Setup for all doctests in documentation pages
    #     using AssemblingGraphs
    #     using Random
    #     using Graphs
    #     using StatsBase
    #     using Combinatorics
    # end
)