using Graphs
using StatsBase


"""
    combine_on_nodes(g1, g2, node_merges)

Combine two graphs `g1` and `g2` by merging nodes based on the `node_merges` vector of 2-tuples.

# Arguments
- `g1`: The first graph to be combined.
- `g2`: The second graph to be combined.
- `node_merges`: A vector specifying the node tuples to merge.

# Returns
A new combined graph.

# Examples
"""
function combine_on_nodes(g1, g2, node_merges)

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
    for nt in sort!(node_merges, by=x -> x[2], rev=true)
        merge_tuple = [nt[1], nt[2] + nv1]
        g_joined = merge_vertices(g_joined, merge_tuple)
    end

    g_joined

end
