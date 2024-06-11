module AssemblingGraphs

include("visualizations.jl")

using Random
using Graphs
using StatsBase

export join_on_nodes,
       join_random_graphs,
       join_iteratively

"""
    combine_on_nodes(g1, g2, join_node_tuples)

Combine two graphs `g1` and `g2` by merging nodes based on the `node_merges` vector of 2-tuples.

# Arguments
- `g1`: The first graph to be combined.
- `g2`: The second graph to be combined.
- `join_node_tuples`: A vector specifying the node tuples to merge.

# Returns
A new combined graph.

# Examples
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

"""
    join_random_graphs(gs, n_nodes_to_merge=1, rng::AbstractRNG = Random.default_rng())

Join two random graphs by merging a specified number of nodes from each graph.

# Arguments
- `gs`: An array of graphs to choose from.
- `n_nodes_to_merge`: The number of nodes to merge from each graph. Default is 1.
- `rng`: The random number generator to use. Default is `Random.default_rng()`.

# Returns
A new graph obtained by joining the input graphs on random nodes from each graph.
"""
function join_random_graphs(gs; n_nodes_to_merge = 1, rng::AbstractRNG = Random.default_rng())

    g1, g2 = sample(rng, gs, 2, replace=false)

    g1_join_nodes = sample(rng, 1:nv(g1), n_nodes_to_merge, replace=false)
    g2_join_nodes = sample(rng, 1:nv(g2), n_nodes_to_merge, replace=false)

    join_node_tuples = [(g1_join_nodes[j], g2_join_nodes[j]) for j in 1:n_nodes_to_merge]
    
    join_on_nodes(g1, g2, join_node_tuples)
end

"""
    join_iteratively(gs; iterations = 1000, n_nodes_to_merge=1, rng::AbstractRNG = Random.default_rng())

Join graphs iteratively by randomly merging nodes.

# Arguments
- `gs`: A vector of graphs to be joined.
- `iterations`: The number of iterations to perform the merging. Default is 1000.
- `n_nodes_to_merge`: The number of nodes to merge in each iteration. Default is 1.
- `rng`: The random number generator to use. Default is `Random.default_rng()`.

# Returns
An array of graphs after performing the iterative joining.

"""
function join_iteratively(gs, n_nodes_to_merge::Int = 1; iterations = 1000, rng::AbstractRNG = Random.default_rng())
    gs_joined = deepcopy(gs)
    for i in 1:iterations
        push!(gs_joined, join_random_graphs(gs_joined, n_nodes_to_merge=n_nodes_to_merge, rng=rng))
    end

    gs_joined
end

"""
    join_iteratively(gs; iterations = 1000, n_nodes_to_merge::Vector=[1], rng::AbstractRNG = Random.default_rng())

Join graphs iteratively by randomly merging nodes from amongst values in `n_nodes_to_merge`
"""
function join_iteratively(gs, n_nodes_to_merge::Vector; iterations = 1000, rng::AbstractRNG = Random.default_rng())
    gs_joined = deepcopy(gs)
    for i in 1:iterations
        push!(gs_joined, join_random_graphs(gs_joined, n_nodes_to_merge=sample(rng, n_nodes_to_merge), rng=rng))
    end

    gs_joined
end

end