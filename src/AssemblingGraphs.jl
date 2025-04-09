module AssemblingGraphs

using Random
using Graphs
using StatsBase
using Combinatorics

export join_on_nodes,
    join_on_random_nodes,
    find_valid_merge_combinations,
    join_on_random_nodes_with_edge_loss,
    join_on_random_nodes_with_edge_loss_efficient,
    join_on_random_nodes_with_edge_loss_neighbor_priority,
    largest_graphs,
    graphs_leq,
    graphs_geq,
    graphs_within,
    pick_two_random_graphs,
    pick_two_graphs_with_minimum_combined_size,
    choose_n_nodes_to_merge_range,
    choose_n_nodes_to_merge,
    join_on_random_graphs,
    join_on_random_graphs_merge_limited,
    join_on_random_graphs_size_limited,
    join_on_random_graphs_with_size_control,
    join_iteratively,
    join_iteratively_control,
    join_iteratively_sweep,
    join_until,
    write_to_assembly_file,
    read_from_assembly_file,
    write_to_edge_list,
    read_from_edge_list,
    find_independent_sets,
    find_maximal_independent_set,
    plot_sequence,
    plot_sequence_example,
    compute_reference_positions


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

    nv1, nv2 = nv(g1), nv(g2)

    # Check if it's possible to merge n_nodes_to_merge
    min_nodes = minimum([nv1,nv2])
    if n_nodes_to_merge > min_nodes
        # @info "n_nodes_to_merge is greater than the smaller graph, setting to minimum([nv1,nv2])" n_nodes_to_merge min_nodes
        n_nodes_to_merge = min_nodes
    end

    g1_join_nodes = sample(rng, 1:nv1, n_nodes_to_merge, replace=false)
    g2_join_nodes = sample(rng, 1:nv2, n_nodes_to_merge, replace=false)

    join_node_tuples = [(g1_join_nodes[j], g2_join_nodes[j]) for j in 1:n_nodes_to_merge]

    join_on_nodes(g1, g2, join_node_tuples)

end
"""
    find_valid_merge_combinations(g1, g2, n_nodes_to_merge, target_edges_lost)

Find all combinations of nodes from two graphs that, when merged, would result in exactly 
the specified number of edges being lost.

# Arguments
- `g1`: The first graph.
- `g2`: The second graph.
- `n_nodes_to_merge`: The number of nodes to merge from each graph.
- `target_edges_lost`: The desired number of edges to lose during the merge.

# Returns
A vector of tuples (g1_nodes, g2_nodes) representing valid combinations.

# Throws
- `ArgumentError`: If the constraints cannot be satisfied based on the graph structures.

# Examples
```jldoctest
julia> g1, g2 = complete_graph(4), cycle_graph(4)

julia> length(find_valid_merge_combinations(g1,g1,2,1)) 
36

julia> find_valid_merge_combinations(g1,g1,3,2)
ERROR: ArgumentError

julia> length(find_valid_merge_combinations(g1,g2,3,2))
16

julia> length(find_valid_merge_combinations(g1,g2,4,4))
1
```
"""
function find_valid_merge_combinations(g1, g2, n_nodes_to_merge, target_edges_lost)
    nv1, nv2 = nv(g1), nv(g2)
    
    # Validate inputs
    min_nodes = min(nv1, nv2)
    if n_nodes_to_merge > min_nodes
        throw(ArgumentError("n_nodes_to_merge ($(n_nodes_to_merge)) is greater than the smaller graph's node count ($(min_nodes))"))
    end
    
    if target_edges_lost < 0
        throw(ArgumentError("target_edges_lost must be non-negative"))
    end
    
    # Maximum possible edges that can be lost is the number of edges that appear in both graphs
    # between the nodes we're merging
    # Theoretical maximum is merging two completely connected subgraphs
    theoretical_max_edges_lost = n_nodes_to_merge * (n_nodes_to_merge - 1) ÷ 2
    if target_edges_lost > theoretical_max_edges_lost
        throw(ArgumentError("target_edges_lost ($(target_edges_lost)) exceeds the maximum possible edges that can be lost ($(theoretical_max_edges_lost)) with $(n_nodes_to_merge) nodes"))
    end
    
    # Special case: if we're merging just one node, no edges can be lost
    if n_nodes_to_merge == 1 && target_edges_lost > 0
        throw(ArgumentError("Cannot lose edges when merging only one node"))
    end
    
    # Get all possible combinations of nodes that we could merge
    g1_node_combinations = collect(combinations(1:nv1, n_nodes_to_merge))
    g2_node_combinations = collect(combinations(1:nv2, n_nodes_to_merge))
    
    # Find combinations that satisfy our edge loss constraint
    valid_combinations = []

    for g1_nodes in g1_node_combinations
        for g2_nodes in g2_node_combinations
            edges_lost = 0
            
            # Check each pair of nodes in the combination
            for i in 1:n_nodes_to_merge
                for j in (i+1):n_nodes_to_merge
                    # An edge is lost only if it exists in both graphs
                    edge_in_g1 = has_edge(g1, g1_nodes[i], g1_nodes[j])
                    edge_in_g2 = has_edge(g2, g2_nodes[i], g2_nodes[j])
                    
                    if edge_in_g1 && edge_in_g2
                        edges_lost += 1
                    end
                end
            end
            
            if edges_lost == target_edges_lost
                push!(valid_combinations, (g1_nodes, g2_nodes))
            end
        end
    end
    
    if isempty(valid_combinations)
        throw(ArgumentError("No combination of nodes can satisfy the constraint of losing exactly $(target_edges_lost) edges"))
    end
    
    return valid_combinations
end

"""
    find_valid_merge_combinations_neighbor_priority(g1, g2, n_nodes_to_merge, target_edges_lost; rng::AbstractRNG=Random.default_rng())

Find a valid combination of nodes from two graphs that, when merged, would result in exactly 
the specified number of edges being lost. Optimized to first check combinations that are
most likely to satisfy the edge loss constraint.

# Arguments
- `g1`: The first graph.
- `g2`: The second graph.
- `n_nodes_to_merge`: The number of nodes to merge from each graph.
- `target_edges_lost`: The desired number of edges to lose during the merge.
- `rng`: Random number generator to use. Default is `Random.default_rng()`.

# Returns
A tuple (g1_nodes, g2_nodes) representing a valid combination of nodes to merge.

# Throws
- `ArgumentError`: If the constraints cannot be satisfied.
"""
function find_valid_merge_combinations_neighbor_priority(g1, g2, n_nodes_to_merge, target_edges_lost; rng::AbstractRNG=Random.default_rng())
    nv1, nv2 = nv(g1), nv(g2)
    
    # Validate inputs
    min_nodes = min(nv1, nv2)
    if n_nodes_to_merge > min_nodes
        throw(ArgumentError("n_nodes_to_merge ($(n_nodes_to_merge)) is greater than the smaller graph's node count ($(min_nodes))"))
    end
    
    if target_edges_lost < 0
        throw(ArgumentError("target_edges_lost must be non-negative"))
    end
    
    # Maximum possible edges that can be lost
    theoretical_max_edges_lost = n_nodes_to_merge * (n_nodes_to_merge - 1) ÷ 2
    if target_edges_lost > theoretical_max_edges_lost
        throw(ArgumentError("target_edges_lost ($(target_edges_lost)) exceeds the maximum possible edges that can be lost ($(theoretical_max_edges_lost)) with $(n_nodes_to_merge) nodes"))
    end
    
    # Special case: if we're merging just one node, no edges can be lost
    if n_nodes_to_merge == 1 && target_edges_lost > 0
        throw(ArgumentError("Cannot lose edges when merging only one node"))
    end
    
    # Generate all possible combinations for each graph
    g1_node_combinations = collect(combinations(1:nv1, n_nodes_to_merge))
    g2_node_combinations = collect(combinations(1:nv2, n_nodes_to_merge))
    
    # Group combinations by their number of internal edges
    g1_combinations_by_edges = Dict{Int, Vector{Vector{Int}}}()
    for nodes in g1_node_combinations
        edge_count = count_internal_edges(g1, nodes)
        if !haskey(g1_combinations_by_edges, edge_count)
            g1_combinations_by_edges[edge_count] = []
        end
        push!(g1_combinations_by_edges[edge_count], nodes)
    end
    
    g2_combinations_by_edges = Dict{Int, Vector{Vector{Int}}}()
    for nodes in g2_node_combinations
        edge_count = count_internal_edges(g2, nodes)
        if !haskey(g2_combinations_by_edges, edge_count)
            g2_combinations_by_edges[edge_count] = []
        end
        push!(g2_combinations_by_edges[edge_count], nodes)
    end
    
    # Shuffle each group for randomness
    for edge_count in keys(g1_combinations_by_edges)
        shuffle!(rng, g1_combinations_by_edges[edge_count])
    end
    
    for edge_count in keys(g2_combinations_by_edges)
        shuffle!(rng, g2_combinations_by_edges[edge_count])
    end
    
    # For each potential combination of edge counts that could result in our target
    # e.g., if target_edges_lost = 2, we might want (2,2), (3,2), (2,3), etc.
    for g1_edge_count in 0:theoretical_max_edges_lost
        for g2_edge_count in 0:theoretical_max_edges_lost
            # Check if this combination of edge counts could result in our target
            # An edge is lost only if it exists in both graphs
            # So the maximum possible edges lost is min(g1_edge_count, g2_edge_count)
            max_possible = min(g1_edge_count, g2_edge_count)
            if max_possible < target_edges_lost
                continue  # Not enough potential shared edges
            end
            
            # Skip if we don't have combinations with these edge counts
            if !haskey(g1_combinations_by_edges, g1_edge_count) || 
               !haskey(g2_combinations_by_edges, g2_edge_count)
                continue
            end
            
            # Check combinations with these edge counts
            for g1_nodes in g1_combinations_by_edges[g1_edge_count]
                for g2_nodes in g2_combinations_by_edges[g2_edge_count]
                    # Count actual edges lost when these specific nodes are merged
                    edges_lost = 0
                    for i in 1:n_nodes_to_merge
                        for j in (i+1):n_nodes_to_merge
                            # An edge is lost only if it exists in both graphs
                            edge_in_g1 = has_edge(g1, g1_nodes[i], g1_nodes[j])
                            edge_in_g2 = has_edge(g2, g2_nodes[i], g2_nodes[j])
                            
                            if edge_in_g1 && edge_in_g2
                                edges_lost += 1
                            end
                        end
                    end
                    
                    if edges_lost == target_edges_lost
                        return (g1_nodes, g2_nodes)
                    end
                end
            end
        end
    end
    
    throw(ArgumentError("No combination of nodes can satisfy the constraint of losing exactly $(target_edges_lost) edges"))
end

"""
    count_internal_edges(g, nodes)

Count the number of edges between the specified nodes in graph `g`.

# Arguments
- `g`: The graph to examine.
- `nodes`: An array of node indices.

# Returns
The number of edges between the specified nodes.
"""
function count_internal_edges(g, nodes)
    edges_count = 0
    for i in 1:length(nodes)
        for j in (i+1):length(nodes)
            if has_edge(g, nodes[i], nodes[j])
                edges_count += 1
            end
        end
    end
    return edges_count
end

"""
    find_valid_merge_combinations_efficient(g1, g2, n_nodes_to_merge, target_edges_lost; rng::AbstractRNG=Random.default_rng())

Find a valid combination of nodes from two graphs that, when merged, would result in exactly 
the specified number of edges being lost. Checks all possible combinations in a random order.

# Arguments
- `g1`: The first graph.
- `g2`: The second graph.
- `n_nodes_to_merge`: The number of nodes to merge from each graph.
- `target_edges_lost`: The desired number of edges to lose during the merge.
- `rng`: Random number generator to use. Default is `Random.default_rng()`.

# Returns
A tuple (g1_nodes, g2_nodes) representing a valid combination of nodes to merge.

# Throws
- `ArgumentError`: If the constraints cannot be satisfied.
"""
function find_valid_merge_combinations_efficient(g1, g2, n_nodes_to_merge, target_edges_lost; rng::AbstractRNG=Random.default_rng())
    nv1, nv2 = nv(g1), nv(g2)
    
    # Validate inputs
    min_nodes = min(nv1, nv2)
    if n_nodes_to_merge > min_nodes
        throw(ArgumentError("n_nodes_to_merge ($(n_nodes_to_merge)) is greater than the smaller graph's node count ($(min_nodes))"))
    end
    
    if target_edges_lost < 0
        throw(ArgumentError("target_edges_lost must be non-negative"))
    end
    
    # Maximum possible edges that can be lost
    theoretical_max_edges_lost = n_nodes_to_merge * (n_nodes_to_merge - 1) ÷ 2
    if target_edges_lost > theoretical_max_edges_lost
        throw(ArgumentError("target_edges_lost ($(target_edges_lost)) exceeds the maximum possible edges that can be lost ($(theoretical_max_edges_lost)) with $(n_nodes_to_merge) nodes"))
    end
    
    # Special case: if we're merging just one node, no edges can be lost
    if n_nodes_to_merge == 1 && target_edges_lost > 0
        throw(ArgumentError("Cannot lose edges when merging only one node"))
    end
    
    # Generate all possible combinations
    g1_node_combinations = collect(combinations(1:nv1, n_nodes_to_merge))
    g2_node_combinations = collect(combinations(1:nv2, n_nodes_to_merge))
    
    # Shuffle the combinations for randomness
    shuffle!(rng, g1_node_combinations)
    shuffle!(rng, g2_node_combinations)
    
    # Check combinations in a random order
    for g1_nodes in g1_node_combinations
        for g2_nodes in g2_node_combinations
            # Count edges lost
            edges_lost = 0
            for i in 1:n_nodes_to_merge
                for j in (i+1):n_nodes_to_merge
                    # An edge is lost only if it exists in both graphs
                    edge_in_g1 = has_edge(g1, g1_nodes[i], g1_nodes[j])
                    edge_in_g2 = has_edge(g2, g2_nodes[i], g2_nodes[j])
                    
                    if edge_in_g1 && edge_in_g2
                        edges_lost += 1
                    end
                end
            end
            
            if edges_lost == target_edges_lost
                return (g1_nodes, g2_nodes)
            end
        end
    end
    
    throw(ArgumentError("No combination of nodes can satisfy the constraint of losing exactly $(target_edges_lost) edges"))
end

"""
    join_on_random_nodes_with_edge_loss_efficient(g1, g2; n_nodes_to_merge=1, target_edges_lost=0, rng::AbstractRNG=Random.default_rng())

Join two graphs `g1` and `g2` by selecting nodes that, when merged, will result in exactly
the specified number of edges being lost.

# Arguments
- `g1`: The first graph to join.
- `g2`: The second graph to join.
- `n_nodes_to_merge`: The number of nodes to select and merge from each graph. Default is 1.
- `target_edges_lost`: The desired number of edges to lose during the merge. Default is 0.
- `rng::AbstractRNG`: The random number generator to use. Default is `Random.default_rng()`.

# Returns
A new combined graph that satisfies the edge loss constraint.

# Throws
- `ArgumentError`: If the constraints cannot be satisfied.
"""
function join_on_random_nodes_with_edge_loss_efficient(g1, g2; n_nodes_to_merge=1, target_edges_lost=0, rng::AbstractRNG=Random.default_rng())
    
    # Find a valid combination of nodes to merge
    g1_join_nodes, g2_join_nodes = find_valid_merge_combinations_efficient(g1, g2, n_nodes_to_merge, target_edges_lost; rng=rng)
    
    # Create join node tuples
    join_node_tuples = [(g1_join_nodes[j], g2_join_nodes[j]) for j in 1:n_nodes_to_merge]
    
    # Perform the join
    return join_on_nodes(g1, g2, join_node_tuples)
end

"""
    join_on_random_nodes_with_edge_loss(g1, g2; n_nodes_to_merge=1, target_edges_lost=0, rng::AbstractRNG=Random.default_rng())

Join two graphs `g1` and `g2` by selecting nodes that, when merged, will result in exactly
the specified number of edges being lost.

# Arguments
- `g1`: The first graph to join.
- `g2`: The second graph to join.
- `n_nodes_to_merge`: The number of nodes to select and merge from each graph. Default is 1.
- `target_edges_lost`: The desired number of edges to lose during the merge. Default is 0.
- `rng::AbstractRNG`: The random number generator to use. Default is `Random.default_rng()`.

# Returns
A new combined graph that satisfies the edge loss constraint.

# Throws
- `ArgumentError`: If the constraints cannot be satisfied.
"""
function join_on_random_nodes_with_edge_loss_neighbor_priority(g1, g2; n_nodes_to_merge=1, target_edges_lost=0, rng::AbstractRNG=Random.default_rng())
    
    # Find a valid combination of nodes to merge
    g1_join_nodes, g2_join_nodes = find_valid_merge_combinations_neighbor_priority(g1, g2, n_nodes_to_merge, target_edges_lost; rng=rng)
    
    # Create join node tuples
    join_node_tuples = [(g1_join_nodes[j], g2_join_nodes[j]) for j in 1:n_nodes_to_merge]
    
    # Perform the join
    return join_on_nodes(g1, g2, join_node_tuples)
end

"""
    join_on_random_nodes_with_edge_loss(g1, g2; n_nodes_to_merge=1, target_edges_lost=0, rng::AbstractRNG=Random.default_rng())

Join two graphs `g1` and `g2` by selecting nodes that, when merged, will result in exactly
the specified number of edges being lost.

# Arguments
- `g1`: The first graph to join.
- `g2`: The second graph to join.
- `n_nodes_to_merge`: The number of nodes to select and merge from each graph. Default is 1.
- `target_edges_lost`: The desired number of edges to lose during the merge. Default is 0.
- `rng::AbstractRNG`: The random number generator to use. Default is `Random.default_rng()`.

# Returns
A new combined graph that satisfies the edge loss constraint.

# Throws
- `ArgumentError`: If the constraints cannot be satisfied based on the graph structures.
"""
function join_on_random_nodes_with_edge_loss(g1, g2; n_nodes_to_merge=1, target_edges_lost=0, rng::AbstractRNG=Random.default_rng())
    
    # Find valid combinations of nodes to merge
    valid_combinations = find_valid_merge_combinations(g1, g2, n_nodes_to_merge, target_edges_lost)
    
    # Pick a random valid combination
    chosen = rand(rng, valid_combinations)
    g1_join_nodes, g2_join_nodes = chosen
    
    # Create join node tuples
    join_node_tuples = [(g1_join_nodes[j], g2_join_nodes[j]) for j in 1:n_nodes_to_merge]
    
    # Perform the join
    return join_on_nodes(g1, g2, join_node_tuples)
end
"""
    Return a copy of gs with only the largest graphs (by number of nodes)
"""
largest_graphs(gs) = filter(x -> nv(x) == maximum(map(nv, gs)), gs)
graphs_leq(gs, maxnv) = filter(x -> nv(x) <= maxnv, gs)
graphs_geq(gs, minnv) = filter(x -> nv(x) >= minnv, gs)
graphs_within(gs,minnv,maxnv) = filter(x -> maxnv>= nv(x) >= minnv, gs)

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

"""
    pick_two_graphs_with_minimum_combined_size(gs, min_nv_after_merge; join_by=:random, rng=Random.default_rng())

Select two graphs from a collection that can be merged to meet a minimum vertex requirement.

# Arguments
- `gs::Vector{<:AbstractGraph}`: Collection of graphs to sample from
- `min_nv_after_merge::Int`: Minimum number of vertices required after merging
- `join_by`: The strategy for selecting the graphs. Valid inputs are :largest and :random.
- `rng::AbstractRNG=Random.default_rng()`: Random number generator for sampling

# Returns
- `Tuple{AbstractGraph,AbstractGraph}`: A pair of graphs (g1, g2) where g1 is sampled from the
  largest graphs and g2 is chosen to satisfy the minimum vertex constraint

# Examples
```jldoctest
julia> gs = [path_graph(i) for i in 2:4];

julia> g1, g2 = pick_two_graphs_with_minimum_combined_size(gs, 4);

julia> nv(g1) + nv(g2) - 1 ≥ 4  # Verifies minimum size constraint
true

julia> pick_two_graphs_with_minimum_combined_size(gs, 8); # Throws error if minimum size exceeds maximum possible
ERROR: DomainError with 8:
min_nv_after_merge must be ≤ nv(largest)*2 - 1 (currently 7)
```

# Implementation Details
- First graph (g1) is always sampled from the largest graphs in the collection
- Second graph (g2) is chosen based on the minimum vertex requirement:
  * If min_nv_after_merge <= nv(g1): g2 can be any graph
  * If min_nv_after_merge > nv(g1): g2 must satisfy size constraints for valid merge

# Throws
- `DomainError`: If min_nv_after_merge < nv(largest) or > nv(largest)*2 - 1
- `ArgumentError`: If gs is empty or if no valid g2 exists for the given constraints
"""
function pick_two_graphs_with_minimum_combined_size(
    gs, 
    min_nv_after_merge; 
    join_by=:largest, 
    rng::AbstractRNG=Random.default_rng()
    )
    # Largest graph in gs
    glargest = sample(rng, largest_graphs(gs), 1)[1]
    nvlargest = nv(glargest)
    max_nv_theoretically_possible = (nvlargest*2)-1 # maximum graph size theoretically possible from merging two largest graphs
    
    # Error if overconstrained
    if min_nv_after_merge > max_nv_theoretically_possible
        throw(DomainError(min_nv_after_merge, "min_nv_after_merge must be ≤ nv(largest)*2 - 1 (currently $max_nv_theoretically_possible)"))
    end

    # Choose first graph
    if join_by == :random
        # Sample a graph that can possibly be as big as min_nv_after_merge if combined with the largest graph
        min_nv1 = min_nv_after_merge - nvlargest + 1
        g1 = sample(rng, graphs_with_nv_get(gs, min_nv1)) 
    elseif join_by == :largest
        g1 = glargest
    end

    # N nodes
    nv1 = nv(g1)
    
    if min_nv_after_merge <= nv1
        # graph choice unconstrained, and n_nodes_to_merge unconstrained
        g2 = sample(rng, gs)
    else # (min_nv_after_merge > nv1)
        # merged graph is strictly larger than first graph chosen, and doesn't exceed maximum possible size from merging the chosen graph with largest graph
        min_nv2 = min_nv_after_merge - nv(g1) + 1 
        g2 = sample(rng, graphs_with_nv_get(gs, min_nv2))
    end
    g1, g2
end

"""
    choose_n_nodes_to_merge(n_nodes_to_merge::Nothing; rng::AbstractRNG = Random.default_rng())
    choose_n_nodes_to_merge(n_nodes_to_merge::Integer; rng::AbstractRNG = Random.default_rng()) 
    choose_n_nodes_to_merge(n_nodes_to_merge::Vector{Integer}; rng::AbstractRNG = Random.default_rng()) 
    choose_n_nodes_to_merge(n_nodes_to_merge::UnitRange; rng::AbstractRNG = Random.default_rng())

Choose the number of nodes to merge between graphs.

# Arguments
- `n_nodes_to_merge`: Number of nodes to merge. Can be:
    * `Integer`: Fixed number of nodes
    * `Vector{Integer}`: Options to randomly sample from
    * `UnitRange` : Range to randomly sample from
    * `Nothing`: Return nothing
- `rng`: Random number generator (default: `Random.default_rng()`)

# Returns
- If `n_nodes_to_merge` is Nothing, returns nothing
- If `n_nodes_to_merge` is an Integer, returns the same integer
- If `n_nodes_to_merge` is a Vector{Integer} or UnitRange, returns a random sample from the vector or UnitRange

# Examples
```julia
# Method 1
choose_n_nodes_to_merge(5)  # Returns 5
choose_n_nodes_to_merge([1,2,3])  # Returns random choice from 1,2,3
choose_n_nodes_to_merge(1:5)  # Returns random choice in the range 1:5
choose_n_nodes_to_merge(nothing)  # Returns nothing
```
"""
choose_n_nodes_to_merge(n_nodes_to_merge::Nothing; rng::AbstractRNG=Random.default_rng()) = nothing
choose_n_nodes_to_merge(n_nodes_to_merge::Integer; rng::AbstractRNG=Random.default_rng()) = n_nodes_to_merge
choose_n_nodes_to_merge(n_nodes_to_merge::Vector{Integer}; rng::AbstractRNG=Random.default_rng()) = sample(rng, n_nodes_to_merge)
choose_n_nodes_to_merge(n_nodes_to_merge::UnitRange; rng::AbstractRNG=Random.default_rng()) = sample(rng, n_nodes_to_merge)

"""
    choose_n_nodes_to_merge_range(g1::AbstractGraph, g2::AbstractGraph; merged_min=nothing, merged_max=nothing)
    choose_n_nodes_to_merge_range(g1::AbstractGraph, g2::AbstractGraph, merge_style::Symbol, min_nodes::Integer)

Compute valid range of nodes that can be merged between two graphs.

# Arguments
- `g1`, `g2`: Input graphs to merge
- `merged_min`: Minimum nodes in merged graph (default: max(nv(g1), nv(g2)))
- `merged_max`: Maximum nodes in merged graph (default: nv(g1) + nv(g2) - 1)
- `merge_style`: Style of merge size control:
    * `:unconstrained`: Result can be any valid size
    * `:exact`: Result will have exactly `min_nodes` vertices
    * `:leq`: Result will have ≤ `min_nodes` vertices
    * `:geq`: Result will have ≥ `min_nodes` vertices
- `min_nodes`: Target number of nodes in result (required for styled merges)

# Returns
`UnitRange{Int}`: Range of valid merge counts, where each value represents a possible
number of nodes to merge between the graphs.

# Examples
```jldoctest
julia> g1, g2 = path_graph(3), path_graph(2);

julia> choose_n_nodes_to_merge_range(g1, g2) # Basic range computation
1:2

julia> g1, g2 = path_graph(10), path_graph(5); # With size constraints

julia> choose_n_nodes_to_merge_range(g1, g2, :geq, 9)
1:5

julia> choose_n_nodes_to_merge_range(g1, g2, :geq, 11)
1:4

julia> choose_n_nodes_to_merge_range(g1, g2, :exact, 12) # Using merge styles
3

julia> choose_n_nodes_to_merge_range(g1, g2, :leq, 12)
3:5

julia> choose_n_nodes_to_merge_range(g1, g2, :geq, -11)
1:5

julia> choose_n_nodes_to_merge_range(g1, g2, :leq, 1000)
1:5

julia> choose_n_nodes_to_merge_range(g1, g2, :geq, 15) # Error cases
ERROR: DomainError

julia> choose_n_nodes_to_merge_range(g1, g2, :leq, 9)
ERROR: DomainError

julia> choose_n_nodes_to_merge_range(g1, g2, :exact, 0)
ERROR: DomainError

julia> choose_n_nodes_to_merge_range(g1, g2, :exact, 1000)
ERROR: DomainError
```
"""
function choose_n_nodes_to_merge_range(g1, g2, merge_style, nv_joined)

    # Number of nodes to merge for an exact size
    nv1, nv2 = nv(g1), nv(g2)
    nv_joined_max = nv1+nv2-1

    # Check if the desired graph is possible to reach
    n_nodes_to_merge_exact = nv1 + nv2 - nv_joined
    if merge_style == :exact
        if n_nodes_to_merge_exact < 1
            throw(DomainError("n_nodes_to_merge_exact <1: No valid number of nodes for an exact merge"))
        # elseif n_nodes_to_merge_exact > nv_joined_max # redundant with below condition
        #     throw(DomainError("No valid number of nodes for an exact merge"))
        elseif n_nodes_to_merge_exact > minimum([nv1, nv2]) 
            throw(DomainError("n_nodes_to_merge_exact > minimum([nv1, nv2]): No valid number of nodes for an exact merge"))
        end 
    elseif merge_style==:leq
        nv_joined < maximum([nv1, nv2]) && throw(DomainError(nv_joined, "Merged graph can't have less nodes than the largest graph"))
    elseif merge_style==:geq
        nv_joined > (nv1 + nv2 - 1) && throw(DomainError(nv_joined, "Merged graph can't have more nodes than nv1+nv2-1"))
    end

    # If the desired constraints are too relaxed, set bounds within range of maximum flexibility
    nv_joined = (nv_joined < 1) ? 1 : (nv_joined > nv_joined_max) ? nv_joined_max : nv_joined
    n_nodes_to_merge_exact = nv1 + nv2 - nv_joined

    # Decide the number of nodes to merge
    if merge_style==:unconstrained
        # can lead to graph smaller, larger, or same size as target; ignores nv_joined
        n_nodes_to_merge_range = 1:minimum([nv1, nv2]) #choose_n_nodes_to_merge_range(g1, g2)
    elseif merge_style==:exact
        # graph will be exact size as nv_joined
        n_nodes_to_merge_range = n_nodes_to_merge_exact
    elseif merge_style==:leq
        # graph will be the same size as the target, or smaller (possible that constraints will prevent smaller)
        n_nodes_to_merge_range = n_nodes_to_merge_exact:minimum([nv1, nv2]) #choose_n_nodes_to_merge_range(g1, g2, merged_min=n_nodes_to_merge_exact) # change to merged_min
    elseif merge_style==:geq
        # graph will be the same size as the target, or larger (possible that constraints will prevent larger)
        n_nodes_to_merge_range = 1:minimum([n_nodes_to_merge_exact,minimum([nv1, nv2])]) #choose_n_nodes_to_merge_range(g1, g2, merged_min=n_nodes_to_merge_exact)
    end

    n_nodes_to_merge_range
end

# Ignores the last argument
choose_n_nodes_to_merge_range(g1::AbstractGraph, g2::AbstractGraph) = choose_n_nodes_to_merge_range(g1, g2, :unconstrained, 0)

# Called by join_on_random_graphs
function _join_on_random_graphs_internal(
    gs,
    p_force_largest::Real,
    rng::AbstractRNG,
    n_nodes_to_merge::Union{Integer,Nothing,Vector,UnitRange}=nothing,
    g_joined_size_limit::Union{Integer,Nothing}=nothing
)
    # Determine join strategy
    join_by = rand(rng) < p_force_largest ? :largest : :random
    
    # Pick graphs
    g1, g2 = pick_two_random_graphs(gs, join_by=join_by, rng=rng)
    # @show nv(g1), nv(g2)
    
    # Determine number of nodes to merge based on provided constraints
    nodes_to_merge = if n_nodes_to_merge isa Integer
        n_nodes_to_merge
    elseif n_nodes_to_merge isa Vector
        sample(rng, n_nodes_to_merge)
    elseif n_nodes_to_merge isa UnitRange
        sample(rng, n_nodes_to_merge)
    elseif !isnothing(g_joined_size_limit)
        sample(rng, choose_n_nodes_to_merge_range(g1, g2, :leq, g_joined_size_limit)) #merged_max=g_joined_size_limit))
    else
        sample(rng, choose_n_nodes_to_merge_range(g1, g2))
    end
    
    # Join the graphs
    # @show nodes_to_merge
    g_joined = join_on_random_nodes(g1, g2, n_nodes_to_merge=nodes_to_merge, rng=rng)
    
    return (g_joined=g_joined, g1=g1, g2=g2, n_nodes_to_merge=nodes_to_merge)
end

# Public interface functions
"""
    join_on_random_graphs(gs; p_force_largest=0, rng=Random.default_rng(), collect_data=false)

Join two randomly selected graphs from a collection, randomly selecting the number of nodes to join on.

# Arguments
- `gs`: A collection of graphs
- `p_force_largest::Real=0`: Probability (0-1) of forcing one of the selected graphs to be a largest graph. NOTE: At 0, all graphs, including the largest, have an equal chance to be chosen.
- `rng::AbstractRNG=Random.default_rng()`: Random number generator
- `collect_data::Bool=false`: Whether to collect detailed metrics

# Returns
If `collect_data=false` (default):
- The merged graph

If `collect_data=true`:
Named tuple containing:
- `g_joined`: The merged graph
- `g1`: First selected graph
- `g2`: Second selected graph
- `n_nodes_to_merge`: Number of nodes merged

# Examples
```julia
# Basic usage with default parameters
gs = [path_graph(i) for i in 2:4]
result = join_on_random_graphs(gs)

# Using probabilistic join strategy (80% largest, 20% random) with data collection
result = join_on_random_graphs(gs, p_force_largest=0.8, collect_data=true)
```
"""
function join_on_random_graphs(
    gs;
    p_force_largest::Real=0,
    rng::AbstractRNG=Random.default_rng(),
    collect_data::Bool=false
)
    result = _join_on_random_graphs_internal(gs, p_force_largest, rng)
    return collect_data ? result : result.g_joined
end

"""
    join_on_random_graphs_merge_limited(gs; n_nodes_to_merge, p_force_largest=0, rng=Random.default_rng(), collect_data=false)

Join two randomly selected graphs from a collection on a specific number of nodes.

# Arguments
- `gs`: A collection of graphs
- `n_nodes_to_merge::Integer`: Number of nodes to merge between graphs
- `p_force_largest::Real=0`: Probability (0-1) of forcing one of the selected graphs to be a largest graph. NOTE: At 0, all graphs, including the largest, have an equal chance to be chosen.
- `rng::AbstractRNG=Random.default_rng()`: Random number generator
- `collect_data::Bool=false`: Whether to collect detailed metrics

# Returns
If `collect_data=false` (default):
- The merged graph

If `collect_data=true`:
Named tuple containing:
- `g_joined`: The merged graph
- `g1`: First selected graph
- `g2`: Second selected graph
- `n_nodes_to_merge`: Number of nodes merged

# Examples
```julia
# Basic usage with default parameters
gs = [path_graph(i) for i in 2:4]

# Specifying exact number of nodes to merge
result = join_on_random_graphs(gs, n_nodes_to_merge=2)
```
"""
function join_on_random_graphs_merge_limited(
    gs,
    n_nodes_to_merge::Union{Integer,Vector,UnitRange};
    p_force_largest::Real=0,
    rng::AbstractRNG=Random.default_rng(),
    collect_data::Bool=false
)
    result = _join_on_random_graphs_internal(gs, p_force_largest, rng, n_nodes_to_merge)
    return collect_data ? result : result.g_joined
end

"""
    join_on_random_graphs_size_limited(gs, g_joined_size_limit; p_force_largest=0, rng=Random.default_rng(), collect_data=false)

Join two randomly selected graphs from a collection, such that the joined graph is under the size limit.

# Arguments
- `gs`: A collection of graphs
- `g_joined_size_limit::Integer`: Maximum number of nodes allowed in merged graph
- `p_force_largest::Real=0`: Probability (0-1) of forcing one of the selected graphs to be a largest graph. NOTE: At 0, all graphs, including the largest, have an equal chance to be chosen.
- `rng::AbstractRNG=Random.default_rng()`: Random number generator
- `collect_data::Bool=false`: Whether to collect detailed metrics

# Returns
If `collect_data=false` (default):
- The merged graph

If `collect_data=true`:
Named tuple containing:
- `g_joined`: The merged graph
- `g1`: First selected graph
- `g2`: Second selected graph
- `n_nodes_to_merge`: Number of nodes merged

# Examples
```julia
# Basic usage with default parameters
gs = [path_graph(i) for i in 2:4]
result = join_on_random_graphs(gs)

# Specifying maximum size of merged graph
result = join_on_random_graphs_size_limited(gs, g_joined_size_limit=6)
```
"""
function join_on_random_graphs_size_limited(
    gs,
    g_joined_size_limit::Integer;
    p_force_largest::Real=0,
    rng::AbstractRNG=Random.default_rng(),
    collect_data::Bool=false
)
    result = _join_on_random_graphs_internal(gs, p_force_largest, rng, nothing, g_joined_size_limit)
    return collect_data ? result : result.g_joined
end

# always allows for the possibility of generating random graph of same size with the target in the same number of steps
"""
    join_on_random_graphs_with_size_control(gs, p_force_largest=0; kwargs...)

Merge two randomly selected graphs with controlled size constraints.

# Arguments
- `gs::Vector{<:AbstractGraph}`: Collection of graphs to sample from
- `p_force_largest::Real=0`: Probability (0-1) of forcing one of the selected graphs to be a largest graph. NOTE: At 0, all graphs, including the largest, have an equal chance to be chosen.
- `rng::AbstractRNG=Random.default_rng()`: Random number generator
- `merge_style::Symbol=:unconstrained`: Size control style:
    * `:unconstrained`: Result can be any valid size
    * `:exact`: Result will have exactly min_nodes vertices
    * `:leq`: Result will have ≤ min_nodes vertices
    * `:geq`: Result will have ≥ min_nodes vertices
- `min_nodes::Integer=0`: Target number of vertices in result
- `collect_data::Bool=false`: Whether to collect and return other variables from the joining process

# Returns
If `collect_data=false` (default):
- The merged graph satisfying size constraints

If `collect_data=true`:
Named tuple containing:
- `g_joined`: The merged graph satisfying size constraints
- `g1`: The first graph selected
- `g2`: The second graph selected
- `n_nodes_to_merge`: Number of nodes merged

# Examples
```jldoctest
# Using explicit join strategy
julia> gs = [path_graph(i) for i in 2:4];

julia> g = join_on_random_graphs_with_size_control(gs, min_nodes=4, merge_style=:exact);

julia> nv(g) == 4
true
```
```julia
# Using probabilistic join strategy
julia> result = join_on_random_graphs_with_size_control(gs, 0.8,
           merge_style=:exact,
           min_nodes=5,
           collect_data=true
       );
```
"""
function join_on_random_graphs_with_size_control(
    gs,
    p_force_largest::Real=0;
    rng::AbstractRNG=Random.default_rng(),
    merge_style::Union{Integer,Vector,UnitRange,Symbol}=:unconstrained,
    min_nodes::Integer=0,  # minimum number of nodes to contain in merged graph
    collect_data = false
    )

    join_by = rand(rng) < p_force_largest ? :largest : :random

    # @show min_nodes

    # Pick graphs based on merge_style
    if merge_style isa Union{Vector,UnitRange,Integer}
        g_joined, g1, g2, n_nodes_to_merge = _join_on_random_graphs_internal(
            gs,
            p_force_largest,
            rng,
            merge_style
        )
    elseif merge_style isa Symbol
        
        if merge_style == :unconstrained
            # Ignores min_nodes
            g1, g2 = pick_two_random_graphs(gs, join_by=join_by, rng=rng)
        elseif merge_style == :geq # ignores join by, but it should implicitly be consistent with the join_by in the reference graphs
            nv1min = min_nodes - nv(largest_graphs(gs)[1]) + 1
            g1 = sample(rng, graphs_geq(gs, nv1min))
            nv2min = min_nodes - nv(g1) + 1
            g2 = sample(rng, graphs_geq(gs, nv2min))
        # elseif merge_style == :exact  # ignores join by, but it should implicitly be consistent with the join_by in the reference graphs
        #     nv1min = min_nodes - nv(largest_graphs(gs)[1]) + 1
        #     @show nv(largest_graphs(gs)[1]), nv1min
        #     g1 = sample(rng, graphs_within(gs, nv1min, min_nodes))
        #     nv2min = min_nodes - nv(g1) + 1
        #     @show nv(g1), nv2min
        #     g2 = sample(rng, graphs_within(gs, nv2min, min_nodes))
        end
        # g1, g2 = pick_two_graphs_with_minimum_combined_size(gs, min_nodes; join_by=join_by, rng=rng)
        # @show nv(g1), nv(g2)
        n_nodes_to_merge_range = choose_n_nodes_to_merge_range(g1, g2, merge_style, min_nodes)
        n_nodes_to_merge = choose_n_nodes_to_merge(n_nodes_to_merge_range, rng=rng)
        g_joined = join_on_random_nodes(g1, g2, n_nodes_to_merge=n_nodes_to_merge, rng=rng)
        # @show nv(g_joined)
        # println("~~~~~~~~~~~~~~~~")
    end

    if collect_data
        return(
            g_joined = g_joined, 
            g1 = g1, 
            g2 = g2,
            n_nodes_to_merge = n_nodes_to_merge
        )
    end 

    g_joined

end


"""
    join_iteratively(gs, iterations::Integer, p_force_largest=0; kwargs...)

Join graphs iteratively by merging nodes based on specified criteria.

# Arguments 
- `gs`: An array of graphs to be joined
- `iterations`: Number of iterations to perform join operations
- `p_force_largest::Real=0`: Probability (0-1) of forcing one of the selected graphs to be a largest graph. NOTE: At 0, all graphs, including the largest, have an equal chance to be chosen.
- `n_nodes_to_merge`: Number of nodes to merge from selected graphs. Can be:
    * `Integer`: Fixed number of nodes to merge
    * `Vector{Integer}`: Random selection from these values
    * `UnitRange` : Range to randomly sample from
    * `nothing`: Random selection based on graph constraints (default)
- `rng`: Random number generator for reproducibility
- `collect_data`: Whether to collect and return detailed metrics about the joining process

# Returns
If `collect_data=false` (default):
- Vector of accumulated graphs from the join iterations

If `collect_data=true`:
Named tuple containing:
- `gs_joined`: Vector of all accumulated graphs
- `gs_largest_by_iteration`: Vector of largest graphs at each iteration
- `parents_by_iteration`: Vector of tuples containing the parent graphs for each join
- `n_edges_lost_by_iteration`: Vector tracking edges lost in each join
- `n_nodes_to_merge_by_iteration`: Vector tracking number of nodes merged in each join

# Examples
```julia
# Basic usage

gs = [path_graph(i) for i in 2:4]

result = join_iteratively(gs, 5)

# With data collection

result = join_iteratively(gs, 5, collect_data=true)

largest_graphs = result.gs_largest_by_iteration

edges_lost = result.n_edges_lost_by_iteration
```

"""
function join_iteratively(
    gs, 
    iterations::Integer; 
    p_force_largest::Real=0,
    n_nodes_to_merge::Union{Integer,Vector,UnitRange,Nothing}=nothing, 
    rng::AbstractRNG=Random.default_rng(),
    collect_data::Bool=false
    )

    gs_joined = deepcopy(gs)
    
    # Initialize data collection vectors if needed
    data = collect_data ? (
        gs_largest = Vector{SimpleGraph{Int}}(),
        parents = Vector{Tuple{SimpleGraph{Int}, SimpleGraph{Int}}}(),
        edges_lost = Vector{Int}(),
        nodes_merged = Vector{Int}()
    ) : nothing

    for i in 1:iterations
        # Always collect all data internally
        result = _join_on_random_graphs_internal(
            gs_joined,
            p_force_largest,
            rng,
            n_nodes_to_merge
        )
        
        push!(gs_joined, result.g_joined)
        
        # Store additional data if requested
        if collect_data
            push!(data.gs_largest, sort(gs_joined, by = x -> nv(x), rev = true)[1])
            push!(data.parents, (result.g1, result.g2))
            push!(data.edges_lost, n_edges_lost(result.g1, result.g2, result.g_joined))
            push!(data.nodes_merged, result.n_nodes_to_merge)
        end
    end

    # Return appropriate data based on collect_data flag
    return collect_data ? (
        gs_joined = gs_joined,
        gs_largest_by_iteration = data.gs_largest,
        parents_by_iteration = data.parents,
        n_edges_lost_by_iteration = data.edges_lost,
        n_nodes_to_merge_by_iteration = data.nodes_merged
    ) : gs_joined
end

"""
    join_iteratively_control(
        gs_reference,
        steps_from_end; # when to diverge from gs_reference 
        p_force_largest::Real=0,
        rng::AbstractRNG = Random.default_rng(),
        merge_style=:unconstrained,
        collect_data::Bool=false
    )

Create a controlled variation of a reference graph assembly sequence by diverging from it at a specified number of steps from the end.

# Arguments
- `gs_reference`: Reference sequence of graphs showing the assembly history
- `steps_from_end`: Number of steps from the end at which to start diverging from the reference sequence
- `p_force_largest::Real=0`: Probability (0-1) of forcing one of the selected graphs to be a largest graph. NOTE: At 0, all graphs, including the largest, have an equal chance to be chosen.
- `rng::AbstractRNG=Random.default_rng()`: Random number generator for reproducibility
- `merge_style::Symbol=:unconstrained`: Size control style for merging:
    * `:unconstrained`: Result can be any valid size
    * `:exact`: Result will have exactly min_nodes vertices
    * `:leq`: Result will have ≤ min_nodes vertices
    * `:geq`: Result will have ≥ min_nodes vertices

# Returns
A new sequence of graphs that matches the reference sequence until the divergence point, then follows a new controlled assembly path.

# Examples
```julia
# Create a reference sequence of graph assemblies
gs_ref = [path_graph(i) for i in 2:4]
gs_ref = join_iteratively(gs_ref, 5)

# Create a variation that diverges for the last 2 steps
gs_variant = join_iteratively_control(gs_ref, 2, merge_style=:exact)
```
"""
function join_iteratively_control(
    gs_reference,
    steps_from_end; # when to diverge from gs_reference 
    p_force_largest::Real=0,
    rng::AbstractRNG = Random.default_rng(),
    merge_style::Union{Integer,Vector,UnitRange,Symbol}=:unconstrained,
    collect_data::Bool=false
)
    gs_joined = gs_reference[1:end-steps_from_end]
    gs_to_redo = gs_reference[end-steps_from_end+1:end] # steps of the graph assembly which will be regenerated
    
    # Initialize data collection vectors if needed
    data = collect_data ? (
        gs_largest = Vector{SimpleGraph{Int}}(),
        parents = Vector{Tuple{SimpleGraph{Int}, SimpleGraph{Int}}}(),
        edges_lost = Vector{Int}(),
        nodes_merged = Vector{Int}()
    ) : nothing


    for i in 1:steps_from_end
        # println("end-$(steps_from_end-i+1)")
        
        # First get the graphs to merge and number of nodes
        result = join_on_random_graphs_with_size_control(
            gs_joined, 
            p_force_largest;
            rng=rng,
            merge_style=merge_style,
            min_nodes = nv(gs_to_redo[i]),
            collect_data=collect_data # this is ignored if merge_style=:unconstrained
        )

        push!(gs_joined, result.g_joined)

        # Store additional data if requested
        if collect_data
            push!(data.gs_largest, sort(gs_joined, by = x -> nv(x), rev = true)[1])
            push!(data.parents, (result.g1, result.g2))
            push!(data.edges_lost, n_edges_lost(result.g1, result.g2, result.g_joined))
            push!(data.nodes_merged, result.n_nodes_to_merge)
        end
    end

    # Return appropriate data based on collect_data flag
    return collect_data ? (
        gs_joined = gs_joined,
        gs_largest_by_iteration = data.gs_largest,
        parents_by_iteration = data.parents,
        n_edges_lost_by_iteration = data.edges_lost,
        n_nodes_to_merge_by_iteration = data.nodes_merged
    ) : gs_joined
    
end

"""
    join_until(
        gs, 
        g_joined_size_limit; 
        p_force_largest::Real=0,
        rng::AbstractRNG = Random.default_rng()
        )

Join graphs by randomly merging nodes until a desired size is reached.

# Arguments
- `gs`: A vector of graphs to be joined.
- `g_joined_size_limit`: An Integer representing the maximum number of nodes in the final graph
- `p_force_largest::Real=0`: Probability (0-1) of forcing one of the selected graphs to be a largest graph. NOTE: At 0, all graphs, including the largest, have an equal chance to be chosen.
- `rng`: The random number generator to use. Default is `Random.default_rng()`.

# Returns
An array of graphs after performing the iterative joining.
"""
function join_until(gs, g_joined_size_limit::Integer; p_force_largest::Real=0, rng::AbstractRNG=Random.default_rng())
    gs_joined = deepcopy(gs)
    current_max_nodes = maximum(nv.(gs))

    while current_max_nodes < g_joined_size_limit
        push!(gs_joined, join_on_random_graphs(gs_joined, p_force_largest=p_force_largest, g_joined_size_limit=g_joined_size_limit, rng=rng))
        current_max_nodes = maximum(nv.(gs_joined))
    end
    gs_joined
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
```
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
```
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
```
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
```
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

"""
    find_maximal_independent_set(g::AbstractGraph, current_set::Vector{Int}, candidates::Set{Int})

Helper function that recursively finds all maximal independent sets in a graph by trying both including
and excluding each candidate vertex.

# Arguments
- `g::AbstractGraph`: The input graph
- `current_set::Vector{Int}`: Current independent set being built
- `candidates::Set{Int}`: Set of candidate vertices that could be added

# Returns
- Vector of vectors, where each inner vector is a potential independent set

Internal helper function - users should call find_independent_sets() instead.
"""
function find_maximal_independent_set(g::AbstractGraph, current_set::Vector{Int}, candidates::Set{Int})
    if isempty(candidates)
        return [current_set]
    end
    
    result = Vector{Vector{Int}}()
    v = first(candidates)
    remaining_candidates = copy(candidates)
    delete!(remaining_candidates, v)
    
    # Try including v
    new_set = copy(current_set)
    push!(new_set, v)
    new_candidates = copy(remaining_candidates)
    for n in neighbors(g, v)
        delete!(new_candidates, n)
    end
    append!(result, find_maximal_independent_set(g, new_set, new_candidates))
    
    # Try excluding v
    if !isempty(remaining_candidates)
        append!(result, find_maximal_independent_set(g, current_set, remaining_candidates))
    end
    
    return result
end

"""
    find_independent_sets(g::AbstractGraph)

Find all maximal independent sets in a graph. A maximal independent set is a set of vertices
where no two vertices are adjacent (independent) and no more vertices can be added while
maintaining independence (maximal).

# Arguments
- `g::AbstractGraph`: The input graph

# Returns
- Vector of vectors, where each inner vector represents a maximal independent set
  The sets are sorted first by their first element, then by length

# Examples
```jldoctest
julia> g = path_graph(5)  # A path of 5 vertices: 1--2--3--4--5
{5, 4} undirected simple Int64 graph

julia> sets = find_independent_sets(g)
4-element Vector{Vector{Int64}}:
 [1, 4]
 [2, 4]
 [2, 5]
 [1, 3, 5]

julia> g = cycle_graph(4)  # A cycle of 4 vertices: 1--2--3--4--1
{4, 4} undirected simple Int64 graph

julia> sets = find_independent_sets(g)
2-element Vector{Vector{Int64}}:
 [1, 3]
 [2, 4]

julia> g = complete_graph(3)  # Complete graph on 3 vertices
{3, 3} undirected simple Int64 graph

julia> sets = find_independent_sets(g)
3-element Vector{Vector{Int64}}:
 [1]
 [2]
 [3]
```

# Notes
- The algorithm uses a recursive approach that tries both including and excluding each vertex
- The final output is filtered to ensure only maximal sets are returned (no set is a proper subset of another)
- For a path graph of n vertices, the expected number of maximal independent sets is O(n)
- For a complete graph of n vertices, each vertex forms its own maximal independent set
- For very large graphs, the algorithm's performance may degrade due to the NP-hard nature of finding all maximal independent sets
"""
function find_independent_sets(g::AbstractGraph)
    candidates = Set(vertices(g))
    all_sets = find_maximal_independent_set(g, Int[], candidates)
    
    # Remove non-maximal sets and duplicates
    unique_sets = unique(sort.(all_sets))
    maximal_sets = filter(s -> all(other -> Set(s) == Set(other) || !issubset(Set(s), Set(other)), unique_sets), unique_sets)
    
    return sort(maximal_sets, by=v -> (length(v), v)) # Sort by each element when length is the same
end

function compute_reference_positions(graphs)
    error("Plots, GraphRecipes, NetworkLayout, GeometryBasics packages are required but were not loaded.")
end

function join_iteratively_sweep end
# println("Join Iteratively Called but AnalysisExt not loaded. Import DrWatson and Distributed and Try again.")

function join_iteratively_control_sweep end

function spectral_gap end


# function __init__()
#     # Check if extention should be loaded.
#     @static if isdefined(Base, :get_extension)
        
#         # println("AnalysisExt loading")
#         # Base.get_extension(@__MODULE__, :AnalysisExt)

#         println("VisualizationExt loading")
#         Base.get_extension(@__MODULE__, :VisualizationExt)
#     end
# end

# Load extension files if the corresponding packages are available
function __init__()
    @static if isdefined(Base.Experimental, :register_error_hint)
        Base.Experimental.register_error_hint(MethodError) do io, exc, argtypes, kwargs
            if exc.f === compute_reference_positions 
                print(io, "\nDid you forget to load Graphs, Plots, GraphRecipes, NetworkLayout, GeometryBasics?")
            end
            if exc.f === join_iteratively_sweep
                print(io, "\nDid you forget to load Random, Graphs, StatsBase, DrWatson, Distributed?")
            end
        end
    end
end

end