module AssemblingGraphs

include("visualizations.jl")
include("analysis.jl")

using Random
using Graphs
using StatsBase
using Combinatorics

export join_on_nodes,
    both_node_pairs_are_neighbors,
    join_on_random_nodes,
    largest_graphs,
    pick_two_random_graphs,
    pick_two_graphs_with_minimum_combined_size,
    choose_n_nodes_to_merge_range,
    choose_n_nodes_to_merge_range_min,
    join_on_random_graphs,
    join_iteratively,
    join_until,
    choose_n_nodes_to_merge,
    write_to_assembly_file,
    read_from_assembly_file,
    write_to_edge_list,
    read_from_edge_list

"""
    join_on_nodes(g1, g2, join_node_tuples)

Join two graphs `g1` and `g2` on specified nodes.

# Arguments
- `g1`: The first graph to join.
- `g2`: The second graph to join.
- `join_node_tuples`: A list of tuples specifying the nodes to join on.

# Returns
A new graph resulting from the join operation.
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

# two_nodes_are_neighbors(g, nodes) = length(nodes) == 2 ? nodes[2] in neighbors(g, nodes[1]) : false
## This function only makes sense for joining on two pairs of nodes, not less, not more
# both_node_pairs_are_neighbors(g1, g2, g1_join_nodes, g2_join_nodes) = two_nodes_are_neighbors(g1, g1_join_nodes) && two_nodes_are_neighbors(g2, g2_join_nodes)

n_edges_lost(g1, g2, g_joined) = ne(g1) + ne(g2) - ne(g_joined)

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
    @show join_node_tuples

    join_on_nodes(g1, g2, join_node_tuples)

end
"""
    Return a copy of gs with only the largest graphs (by number of nodes)
"""
largest_graphs(gs) = filter(x -> nv(x) == maximum(map(nv, gs)), gs)

"""
    Return a copy of gs with only graphs with nv ≥ min_nv
"""
graphs_with_nv_get(gs, min_nv) = filter(x -> nv(x) >= min_nv, gs)

"""
    pick_two_random_graphs(gs; join_by=:random, rng::AbstractRNG=Random.default_rng())

Given a collection of graphs `gs`, this function selects two random graphs from the collection and returns them as a tuple `(g1, g2)`. The selection of graphs can be controlled by the `join_by` argument, which determines the strategy for selecting the graphs. The available options for `join_by` are `:random` and `:largest`. If `join_by=:random`, two graphs are randomly selected from `gs`. If `join_by=:largest`, one graph is randomly selected from the largest graphs in `gs`, and the other graph is randomly selected from `gs`. The number of nodes to merge can be specified using the `n_nodes_to_merge` argument. The random number generator used for the selection can be specified using the `rng` argument.

# Arguments
- `gs`: A collection of graphs.
- `join_by`: The strategy for selecting the graphs. Valid inputs are :largest and :random.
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

function pick_two_graphs_with_minimum_combined_size(gs, min_nv_after_merge; rng::AbstractRNG=Random.default_rng())
    g1 = sample(rng, largest_graphs(gs), 1)[1]
    nv1 = nv(g1)
    max_nv_after_merge = (nv1*2)-1 # maximum graph size after merge happens if you pick two largest graphs, and then merge on only 1 node
    if min_nv_after_merge < nv1
        # merged graph must be at least as big as largest
        throw(DomainError(min_nv_after_merge, "min_nv_after_merge must be ≥ nv(largest) (currently $nv1)"))
    elseif min_nv_after_merge == nv1
        # graph choice unconstrained, and n_nodes_to_merge unconstrained
        # technically this doesn't have to be a separate elseif, but it's more explicit
        g2 = sample(rng, gs)
    elseif (min_nv_after_merge > nv1) & (min_nv_after_merge <= max_nv_after_merge)
        # merged graph is strictly larger than largest, and doesn't exceed maximum possible size from merging two largest graphs
        min_nv2 = min_nv_after_merge - nv(g1) + 1 
        g2 = sample(rng, graphs_with_nv_get(gs, min_nv2))
    else # min_nv_after_merge > max_nv_after_merge
        throw(DomainError(min_nv_after_merge, "min_nv_after_merge must be ≤ nv(largest)*2 - 1 (currently $max_nv_after_merge)"))
    end
    g1, g2
end

# """
#     choose_n_nodes_to_merge_range(g1, g2, max_nodes_after_merge::Integer)

# Returns a range of possible number of nodes to merge when combining two graphs `g1` and `g2`. 

# # Arguments
# - `g1`: The first graph.
# - `g2`: The second graph.
# - `max_nodes_after_merge::Integer`: The maximum number of nodes desired after merging graphs. 

# # Notes
# Does not throw error if max_nodes_after_merge is larger than nv1+nv2-1 (largest possible graph after merge), even if that number is unreachable

# # Returns
# A range of possible number of nodes to merge.
# """
# function choose_n_nodes_to_merge_range(g1, g2, max_nodes_after_merge::Integer)
#     nv1, nv2 = nv(g1), nv(g2)
#     max_m = minimum([nv1, nv2])
#     # Does not throw error if max_nodes_after_merge is larger than what is possible after merging graphs
#     if max_nodes_after_merge < maximum([nv1, nv2]) 
#         throw(DomainError(max_nodes_after_merge, "Merged graph can't have less nodes than maximum([nv1, nv2])"))
#     else
#         min_m = maximum([1, nv2 + nv1 - max_nodes_after_merge])
#     end
#     min_m:max_m
# end
# """
#     choose_n_nodes_to_merge_range(g1, g2, min_nodes_after_merge::Integer)

# Returns a range of possible number of nodes to merge when combining two graphs `g1` and `g2`. 

# # Arguments
# - `g1`: The first graph.
# - `g2`: The second graph.
# - `min_nodes_after_merge::Integer`: The minimum number of nodes desired after merging graphs. 

# # Notes
# Does not throw error if min_nodes_after_merge is smaller than minimum([nv1, nv2]) (smallest possible graph after merge), even if that number is unreachable

# # Returns
# A range of possible number of nodes to merge.
# """
# function choose_n_nodes_to_merge_range_min(g1, g2, min_nodes_after_merge::Integer)
#     nv1, nv2 = nv(g1), nv(g2)
#     max_m = nv1 + nv2 - min_nodes_after_merge
#     # Does not throw error if min_nodes_after_merge is smaller than what is possible after merging graphs
#     max_m <= 0 && throw(DomainError(min_nodes_after_merge, "Merged graph can't have more nodes than nv1+nv2-1"))
#     1:max_m    
# end
# """
# If max_nodes==`nothing`, the range will be from 1 to the minimum number of nodes between `g1` and `g2`.
# """
# choose_n_nodes_to_merge_range(g1, g2, max_nodes::Nothing) = 1:minimum([nv(g1), nv(g2)])

## Combine these into a single function
# function choose_n_nodes_to_merge_range_new(g1, g2; merged_min=maximum([nv(g1), nv(g2)]), merged_max=(nv(g1) + nv(g2) - 1))

#     max_m = nv1 + nv2 - merged_min
#     min_m = maximum([1, nv2 + nv1 - merged_max])

#     if merged_max < maximum([nv1, nv2]) 
#         throw(DomainError(merged_max, "Merged graph can't have less nodes than maximum([nv1, nv2])"))
#     elseif max_m <= 0
#         throw(DomainError(merged_min, "Merged graph can't have more nodes than nv1+nv2-1"))
#     end
#     min_m:max_m

# end

"""
    choose_n_nodes_to_merge_range(g1, g2; merged_min=nothing, merged_max=nothing)

Compute valid range of nodes that can be merged between two graphs.

# Arguments
- `g1::AbstractGraph`: First graph
- `g2::AbstractGraph`: Second graph
- `merged_min::Union{Int,Nothing}`: Min nodes in merged graph (default: max(nv(g1), nv(g2)))
- `merged_max::Union{Int,Nothing}`: Max nodes in merged graph (default: nv(g1) + nv(g2) - 1)

# Returns
- `UnitRange{Int}`: Range of valid merge counts

# Examples
```jldoctest
julia> g1, g2 = path_graph(3), path_graph(2);
julia> choose_n_nodes_to_merge_range(g1, g2)
1:4

julia> g1, g2 = path_graph(10), path_graph(9);
julia> choose_n_nodes_to_merge_range(g1, g2, merged_min=9)
1:5
julia> choose_n_nodes_to_merge_range(g1, g2, merged_min=11)
1:4
julia> choose_n_nodes_to_merge_range(g1, g2, merged_min=15)
ERROR: DomainError with 15
julia> choose_n_nodes_to_merge_range(path_graph(10),path_graph(5),merged_min=10, merged_max=13)
2:5
julia> choose_n_nodes_to_merge_range(path_graph(10),path_graph(5),merged_max=9)
ERROR: DomainError with 9:
julia> choose_n_nodes_to_merge_range(path_graph(10),path_graph(5),merged_max=17)
1:5

```
"""
function choose_n_nodes_to_merge_range_new(g1, g2; merged_min=nothing, merged_max=nothing)
    nv1, nv2 = nv(g1), nv(g2)
    merged_min = isnothing(merged_min) ? maximum([nv1, nv2]) : merged_min
    merged_max = isnothing(merged_max) ? (nv1 + nv2 - 1) : merged_max
    max_m = minimum([minimum([nv1, nv2]), nv1 + nv2 - merged_min])
    min_m = maximum([1, nv2 + nv1 - merged_max])

    if merged_max < maximum([nv1, nv2])
        throw(DomainError(merged_max, 
            "Merged graph can't have less nodes than max(nv1, nv2)"))
    elseif max_m <= 0
        throw(DomainError(merged_min, 
            "Merged graph can't have more nodes than nv1+nv2-1"))
    end

    return min_m:max_m
end

"""
    join_on_random_graphs(
        gs; 
        join_by=:random, 
        rng::AbstractRNG=Random.default_rng(),
        max_nodes_after_merge::Union{Integer,Nothing}=nothing, 
        n_nodes_to_merge::Union{Integer,Nothing}=nothing
        )

Join two random graphs from the given collection of graphs.

# Arguments
- `gs`: A collection of graphs.
- `join_by`: The method used to select the graphs to join.  Valid inputs are :largest and :random.
- `rng`: The random number generator to use. Default is `Random.default_rng()`.
- `max_nodes_after_merge`: The maximum number of nodes allowed in the merged graph. Default is `nothing`, implying no constraints (random).
- `n_nodes_to_merge`: The number of nodes to merge from the two selected graphs. Default is `nothing` (random).

# Returns
The merged graph.

# Throws
- `DomainError`: If both `max_nodes_after_merge` and `n_nodes_to_merge` are specified.
"""
function join_on_random_graphs(
    gs; 
    join_by=:random, 
    rng::AbstractRNG=Random.default_rng(),
    max_nodes_after_merge::Union{Integer,Nothing}=nothing, 
    n_nodes_to_merge::Union{Integer,Nothing}=nothing
    )
    # Validate max_nodes_after_merge and n_nodes_to_merge
    if !isnothing(max_nodes_after_merge) && !isnothing(n_nodes_to_merge)
        throw(DomainError(max_nodes_after_merge, "max_nodes_after_merge and n_nodes_to_merge cannot both be specified"))
    end
    # Pick graphs
    g1, g2 = pick_two_random_graphs(gs, join_by=join_by, rng=rng)
    @show g1, g2
    # Decide the number of nodes to merge
    if isnothing(n_nodes_to_merge)
        n_nodes_to_merge = sample(rng,choose_n_nodes_to_merge_range(g1, g2, merged_max=max_nodes_after_merge))
        @show n_nodes_to_merge
    end

    join_on_random_nodes(g1, g2, n_nodes_to_merge=n_nodes_to_merge, rng=rng)

end

# always allows for the possibility of generating random graph of same size with the target in the same number of steps
function join_on_random_constrained(
    gs; 
    join_by=:largest, 
    rng::AbstractRNG=Random.default_rng(),
    merge_style::Symbol=:unconstrained,
    min_nodes::Union{Integer,Nothing}=nothing  # minimum number of nodes to contain in merged graph
    )
    # Pick graphs
    g1, g2 = pick_two_graphs_with_minimum_combined_size(gs, min_nodes; rng=rng)
    # Number of nodes to merge for an exact size
    n_nodes_to_merge_exact = nv(g1) + nv(g2) - min_nodes
    # Decide the number of nodes to merge
    if merge_style==:unconstrained#isnothing(n_nodes_to_merge)
        # can lead to graph smaller, larger, or same size as target 
        n_nodes_to_merge = sample(rng,choose_n_nodes_to_merge_range(g1, g2))
    elseif merge_style==:exact
        # graph will be exact size as min_nodes
        n_nodes_to_merge == n_nodes_to_merge_exact
    elseif merge_style==:leq
        # graph will be the same size as the target, or smaller (possible that constraints will prevent smaller)
        n_nodes_to_merge = sample(rng,choose_n_nodes_to_merge_range(g1, g2, merged_max=n_nodes_to_merge_exact))
    elseif merge_style==:geq
        # graph will be the same size as the target, or larger (possible that constraints will prevent larger)
        n_nodes_to_merge = sample(rng,choose_n_nodes_to_merge_range(g1, g2, merged_min=n_nodes_to_merge_exact))
    end
end


"""
    join_iteratively(
        gs, 
        iterations::Integer=50; 
        n_nodes_to_merge::Union{Integer,Vector,Nothing}=nothing, 
        join_by=:random, 
        rng::AbstractRNG=Random.default_rng()
        )

Join graphs iteratively.

This function joins graphs iteratively by merging nodes based on the specified criteria. It takes the following arguments:

# Arguments 
- `gs`: An array of graphs to be joined.
- `iterations`: The number of iterations to perform the join operation. Default is 50.
- `n_nodes_to_merge`: The number of nodes to merge from the two selected graphs. Default is `nothing` (random).
- `join_by`: The method used to select the graphs to join.  Valid inputs are :largest and :random.
- `rng`: The random number generator to use. Default is `Random.default_rng()`.

# Returns
The collection of graphs accumulated during the join iterations.
"""
function join_iteratively(
    gs, 
    iterations::Integer=50; 
    n_nodes_to_merge::Union{Integer,Vector,Nothing}=nothing, 
    join_by=:random, 
    rng::AbstractRNG=Random.default_rng()
    )

    gs_joined = deepcopy(gs)

    for i in 1:iterations
        @show i
        @show gs_joined
        join_node_arg = choose_n_nodes_to_merge(n_nodes_to_merge, rng=rng)
        push!(gs_joined, join_on_random_graphs(gs_joined, join_by=join_by, n_nodes_to_merge=join_node_arg, rng=rng))
    end
    gs_joined
end

"""
    join_until(
        gs, 
        max_nodes_after_merge; 
        join_by = :random, 
        rng::AbstractRNG = Random.default_rng()
        )

Join graphs by randomly merging nodes until a desired size is reached.

# Arguments
- `gs`: A vector of graphs to be joined.
- `max_nodes_after_merge`: An Integer representing the maximum number of nodes in the final graph
- `join_by`: One of `:random`, `:largest`, or `:weighted`
- `rng`: The random number generator to use. Default is `Random.default_rng()`.

# Returns
An array of graphs after performing the iterative joining.
"""
function join_until(gs, max_nodes_after_merge::Integer=100; join_by=:random, rng::AbstractRNG=Random.default_rng())
    gs_joined = deepcopy(gs)
    current_max_nodes = maximum(nv.(gs))

    while current_max_nodes < max_nodes_after_merge
        push!(gs_joined, join_on_random_graphs(gs_joined, join_by=join_by, max_nodes_after_merge=max_nodes_after_merge, rng=rng))
        current_max_nodes = maximum(nv.(gs_joined))
    end
    gs_joined
end

"""
    choose_n_nodes_to_merge(
        n_nodes_to_merge::Union{Integer,Vector{Integer},Nothing}; 
        rng::AbstractRNG=Random.default_rng()
        )

Choose the number of nodes to merge.

# Arguments
- `n_nodes_to_merge`: The number of nodes to merge. It can be an Integer, a Vector{Integer}, or Nothing.
- `rng`: The random number generator to use. Defaults to `Random.default_rng()`.

# Returns
- If `n_nodes_to_merge` is Nothing, returns nothing.
- If `n_nodes_to_merge` is an Integer, returns the same integer.
- If `n_nodes_to_merge` is a Vector{Integer}, returns a random sample from the vector.

"""
function choose_n_nodes_to_merge(
    n_nodes_to_merge::Union{Integer,Vector{Integer},Nothing}; 
    rng::AbstractRNG=Random.default_rng()
    )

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


"""
    write_to_edge_list(graph::SimpleGraph, filename::String)

Writes the details of a `SimpleGraph` object and edge list. 
The file format consists of a single line for each edge:
n1    n2
n2    n3
n1    n3
...
nN    nM

# Arguments
- `graph::SimpleGraph`: The graph to be written to the file.
- `filename::String`: The path to the file where the graph data will be written.

# Example
```julia
g = SimpleGraph(3)
add_edge!(g, 1, 2)
add_edge!(g, 2, 3)
write_to_edge_list(g, "graph_output.txt")
"""
function write_to_edge_list(graph::SimpleGraph, filename::String)
    # Generate a string that has edges seperated by 4 spaces
    edge_arr = [join([string(dst(e)), "    ", string(src(e))]) for e in edges(graph)]
    combined_lines = join(edge_arr, "\n")
    # Open file and write
    open(filename, "w") do file
        write(file, combined_lines)
    end
end


"""
    read_from_edge_list(filename::String) -> SimpleGraph

Reads an edge list specified by `filename` to construct a graph.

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
edges = read_from_edge_list("graph_data.txt")
"""
function read_from_edge_list(filename::String)
    # Read the edges
    line_arr = readlines(filename)
    # Edge the sources and destinations
    src_dst_strs = split.(line_arr)
    # Convert to integers
    src_dst_ints = [parse.(Int, sd) for sd in src_dst_strs]
    # Get the total number of integers
    all_ints = vcat(src_dst_ints...)
    n = maximum(all_ints)
    # Make the graph
    g = SimpleGraph()
    add_vertices!(g, n)
    # add the edges
    for sd in src_dst_ints
        add_edge!(g, sd[2], sd[1])
    end
    return g
end

end