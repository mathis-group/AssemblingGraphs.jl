module AssemblingGraphs

include("visualizations.jl")
include("analysis.jl")

using Random
using Graphs
using StatsBase
using Combinatorics

export join_on_nodes,
    largest_graphs,
    pick_two_random_graphs,
    both_node_pairs_are_neighbors,
    join_on_random_nodes,
    join_random_graphs,
    join_iteratively,
    join_until,
    write_to_assembly_file,
    read_from_assembly_file

"""
    combine_on_nodes(g1, g2, join_node_tuples)

Combine two graphs `g1` and `g2` by merging nodes based on the `node_merges` vector of 2-tuples.

# Arguments
- `g1`: The first graph to be combined.
- `g2`: The second graph to be combined.
- `join_node_tuples`: A vector specifying the node tuples to merge.

# Returns
A new combined graph.
"""
function join_on_nodes(g1, g2, join_node_tuples)

    g_joined = deepcopy(g1)
    nv1 = nv(g1)

    add_vertices!(g_joined, nv(g2)) # These new nodes are not connected
    # for each edge in g2, add an edge in g_joined, with the labels shifted
    for e in edges(g2)
        add_edge!(g_joined, src(e) + nv1, dst(e) + nv1)
    end

    # Merge all the specified nodes.
    # When nodes are deleted all nodes automatically get relabeled
    # which is why we have to delete from highest->lowest
    for nt in sort!(join_node_tuples, by=x -> x[2], rev=true)
        merge_tuple = [nt[1], nt[2] + nv1]
        g_joined = merge_vertices(g_joined, merge_tuple)
    end

    g_joined

end

two_nodes_are_neighbors(g, nodes) = length(nodes) == 2 ? nodes[2] in neighbors(g, nodes[1]) : false
## This function only makes sense for joining on two pairs of nodes, not less, not more
both_node_pairs_are_neighbors(g1, g2, g1_join_nodes, g2_join_nodes) = two_nodes_are_neighbors(g1, g1_join_nodes) && two_nodes_are_neighbors(g2, g2_join_nodes)

"""
    join_on_random_nodes(g1, g2; n_nodes_to_merge=1, rng::AbstractRNG=Random.default_rng())

Join two graphs `g1` and `g2` by randomly selecting nodes from each graph and merging them.

# Arguments
- `g1`: The first graph to join.
- `g2`: The second graph to join.
- `n_nodes_to_merge`: The number of nodes to randomly select and merge from each graph. Default is 1.
- `rng::AbstractRNG`: The random number generator to use for node selection. Default is `Random.default_rng()`.

# Returns
A new combined graph.
"""
function join_on_random_nodes(g1, g2; n_nodes_to_merge=1, rng::AbstractRNG=Random.default_rng())

    g1_join_nodes = sample(rng, 1:nv(g1), n_nodes_to_merge, replace=false)
    g2_join_nodes = sample(rng, 1:nv(g2), n_nodes_to_merge, replace=false)

    join_node_tuples = [(g1_join_nodes[j], g2_join_nodes[j]) for j in 1:n_nodes_to_merge]

    join_on_nodes(g1, g2, join_node_tuples)

end
"""
    Return a copy of gs with only the largest graphs (by number of nodes)
"""
largest_graphs(gs) = filter(x -> nv(x) == maximum(map(nv, gs)), gs)

"""
    pick_two_random_graphs(gs; join_by=:random, rng::AbstractRNG=Random.default_rng())

Given a collection of graphs `gs`, this function selects two random graphs from the collection and returns them as a tuple `(g1, g2)`. The selection of graphs can be controlled by the `join_by` argument, which determines the strategy for selecting the graphs. The available options for `join_by` are `:random` and `:largest`. If `join_by=:random`, two graphs are randomly selected from `gs`. If `join_by=:largest`, one graph is randomly selected from the largest graphs in `gs`, and the other graph is randomly selected from `gs`. The number of nodes to merge can be specified using the `n_nodes_to_merge` argument. The random number generator used for the selection can be specified using the `rng` argument.

# Arguments
- `gs`: A collection of graphs.
- `join_by`: The strategy for selecting the graphs. Default is `:random`.
- `rng`: The random number generator. Default is `Random.default_rng()`.

# Returns
A tuple `(g1, g2)` containing two randomly selected graphs from `gs`, where g1 is always at least as large as g2
"""
function pick_two_random_graphs(gs; join_by=:random, rng::AbstractRNG=Random.default_rng())
    if join_by == :random
        g1, g2 = sample(rng, gs, 2, replace=false)
    elseif join_by == :largest
        g1 = sample(rng, largest_graphs(gs), 1)[1]
        g2 = sample(rng, gs, 1)[1]
    else
        throw(DomainError(join_by, "Not a valid `join_by` value"))
    end
    g1, g2
end

choose_n_nodes_to_merge_range(g1, g2, max_nodes::Nothing) = 1:minimum([nv(g1), nv(g2)])

function choose_n_nodes_to_merge_range(g1, g2, max_nodes::Integer)
    nv1, nv2 = nv(g1), nv(g2)
    max_m = minimum([nv1, nv2])
    max_nodes <= 0 ? throw(DomainError(max_nodes, "Can't join on 0 nodes")) : (min_m = maximum([1, nv2 + nv1 - max_nodes]))
    min_m:max_m
end

"""
    join_random_graphs(gs, n_nodes_to_merge=1, rng::AbstractRNG = Random.default_rng())

Join two random graphs (replace=false) by merging a specified number of nodes from each graph.

# Arguments
- `gs`: An array of graphs to choose from.
- `join_by`: One of `:random`, `:largest`, or `:weighted`
- `max_nodes`: The largest number nodes in the joinned graph.
- `rng`: The random number generator to use. Default is `Random.default_rng()`.

# Returns
A new graph obtained by joining the input graphs on random nodes from each graph.
"""

function join_random_graphs(gs; join_by=:random, rng::AbstractRNG=Random.default_rng(), beta::Float64=0.0,
    max_nodes::Union{Integer,Nothing}=nothing, n_nodes_to_merge::Union{Integer,Nothing}=nothing)
    # Validate max_nodes and n_nodes_to_merge
    if !isnothing(max_nodes) && !isnothing(n_nodes_to_merge)
        throw(DomainError(max_nodes, "max_nodes and n_nodes_to_merge cannot both be specified"))
    end
    # Pick graphs
    g1, g2 = pick_two_random_graphs(gs, join_by=join_by, rng=rng)
    # Decide the number of nodes to merge
    if isnothing(n_nodes_to_merge)
        node_range = choose_n_nodes_to_merge_range(g1, g2, max_nodes)
        weights = Weights(exp.(-beta .* node_range))
        n_nodes_to_merge = sample(node_range, weights)
        # @show n_nodes_to_merge
    end

    join_on_random_nodes(g1, g2, n_nodes_to_merge=n_nodes_to_merge, rng=rng)

end

"""
    join_iteratively(gs, n_nodes_to_merge::Union{Vector,Integer}=1; join_by = :random, iterations = 50, rng::AbstractRNG = Random.default_rng())

Join graphs iteratively by randomly merging nodes.

# Arguments
- `gs`: A vector of graphs to be joined.
- `n_nodes_to_merge`: The number of nodes to merge in each iteration. Default is 1. If vector is provided, value is chosen at random.
- `join_by`: One of `:random`, `:largest`, or `:weighted`
- `iterations`: The number of iterations to perform the merging. Default is 50.
- `rng`: The random number generator to use. Default is `Random.default_rng()`.

# Returns
An array of graphs after performing the iterative joining.

"""
function join_iteratively(gs, iterations::Integer=50; n_nodes_to_merge::Union{Integer,Vector,Nothing}=nothing,
    join_by=:random, rng::AbstractRNG=Random.default_rng(), beta::Float64=0.0)

    gs_joined = deepcopy(gs)

    for i in 1:iterations
        join_node_arg = choose_n_nodes_to_merge(n_nodes_to_merge, rng=rng)
        push!(gs_joined, join_random_graphs(gs_joined, join_by=join_by, n_nodes_to_merge=join_node_arg, rng=rng))
    end

    gs_joined
end

"""
    join_until(gs, max_nodes; join_by = :random, rng::AbstractRNG = Random.default_rng())

Join graphs by randomly merging nodes until a desired size is reached.

# Arguments
- `gs`: A vector of graphs to be joined.
- `max_nodes`: An Integer representing the maximum number of nodes in the final graph
- `join_by`: One of `:random`, `:largest`, or `:weighted`
- `rng`: The random number generator to use. Default is `Random.default_rng()`.

# Returns
An array of graphs after performing the iterative joining.

"""
function join_until(gs, max_nodes::Integer=100; join_by=:random, rng::AbstractRNG=Random.default_rng(), beta::Float64=0.0)
    gs_joined = deepcopy(gs)
    current_max_nodes = maximum(nv.(gs))

    while current_max_nodes < max_nodes
        new_graph = join_random_graphs(gs_joined, join_by=join_by, max_nodes=max_nodes, rng=rng, beta=beta)
        push!(gs_joined, new_graph)
        current_max_nodes = maximum(nv.(gs_joined))
    end
    gs_joined
end

"""
    generate_join_counts(n_nodes_to_merge; rng)

Generate a vector of node counts that will determine how many nodes are joined in an iterative step

# Arguments
- `n_nodes_to_merge`: The number of nodes to merge in each iteration. Default is 1. If vector is provided, value is chosen at random.
- `rng`: The random number generator to use. Default is `Random.default_rng()`.

# Returns


"""
function choose_n_nodes_to_merge(n_nodes_to_merge::Union{Integer,Vector{Integer},Nothing}; rng::AbstractRNG=Random.default_rng())

    if isnothing(n_nodes_to_merge)
        return nothing
    elseif n_nodes_to_merge isa Integer
        return n_nodes_to_merge
    elseif n_nodes_to_merge isa Vector{Integer}
        return sample(rng, n_nodes_to_merge)
    end
end


"""
    write_to_assembly_file(graph::SimpleGraph, filename::String)

Writes the details of a `SimpleGraph` object to a specified file in a custom assembly format. The file format includes:
- A unique identifier for the graph generated from its hash (first line).
- A list of vertex identifiers (second line).
- A list of edges, where each edge is represented by two integers (third line).
- Arbitrary color labels for vertices (fourth line), and for edges (fifth line), used for potential future extensions.

The function is designed to handle basic graph structures and does not currently utilize vertex or edge colors beyond placeholder values.

# Arguments
- `graph::SimpleGraph`: The graph to be written to the file.
- `filename::String`: The path to the file where the graph data will be written.

# Example
```julia
g = SimpleGraph(3)
add_edge!(g, 1, 2)
add_edge!(g, 2, 3)
write_to_assembly_file(g, "graph_output.txt")
"""
function write_to_assembly_file(graph::SimpleGraph, filename::String)
    # Generate an arbitray name for the graph (first line can be anything)
    name_str = string(hash(graph))
    # Generate a string that has vertex names seperated by a space
    node_str = join(vertices(graph), " ")
    # Generate a string that has edges seperated by a space
    edge_arr = [[src(e), dst(e)] for e in edges(graph)]
    edge_list = vcat(edge_arr...)
    edge_str = join(edge_list, " ")
    # We're not using node colors so just write an arbitray letter for all of them
    node_colors = ["A" for n in vertices(graph)]
    node_color_str = join(node_colors, " ")
    # We're not using edge colors so just write an arbitray letter for all of them
    edge_colors = ["B" for b in edge_arr]
    edge_colors_str = join(edge_colors, " ")
    # Combine the above strings as their own lines
    combined_lines = join([name_str, node_str, edge_str, node_color_str, edge_colors_str], "\n")
    # Open file and write
    open(filename, "w") do file
        write(file, combined_lines)
    end
end


"""
    read_from_assembly_file(filename::String) -> SimpleGraph

Reads an graph file specified by `filename` to construct a graph.

The function expects the file to have a specific format:
- The second line contains space-separated integers representing node identifiers.
- The third line contains space-separated integers representing edges in a flat sequence.

# Arguments
- `filename::String`: The path to the file from which data will be read.

# Returns
- `Vector{Tuple{Int, Int}}`: A vector of tuples where each tuple represents an edge between two nodes as specified in the file.

# Example
```julia
# Assuming the file "graph_data.txt" is formatted correctly:
edges = read_from_assembly_file("graph_data.txt")
"""
function read_from_assembly_file(filename::String)
    lines = readlines(filename)
    g = SimpleGraph()
    # Get nodes
    node_strs = split(lines[2], " ")
    nodes = [parse(Int32, n) for n in node_strs]
    node_dict = Dict{Int,Int}()
    node_count = 0
    for n in nodes
        add_vertex!(g)
        node_count += 1
        node_dict[n] = node_count
    end
    # Edges 
    edge_strs = split(lines[3], " ")
    edge_vec = [parse(Int32, e) for e in edge_strs]
    # ChatGPT take the wheel
    # Transpose the matrix to match the desired output
    matrix = transpose(reshape(edge_vec, 2, :))
    # Convert the matrix into a vector of tuples
    edge_list = [tuple(row...) for row in eachrow(matrix)]
    for e in edge_list
        add_edge!(g, node_dict[e[1]], node_dict[e[2]])
    end
    # Make graph
    return g
end

end
