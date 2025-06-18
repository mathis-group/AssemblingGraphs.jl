using Pkg
Pkg.activate(".")
include("utils/Analysis.jl")
using AssemblingGraphs
using Graphs
using Random
using StatsBase
using DataFrames 
using CSV

## Code to generate connected graphs of a certain number of nodes and edges that are as random as possible
"""
    random_connected_graph(n_nodes::Int, n_edges::Int)

Generate a random connected graph with a specified number of nodes and edges.

# Arguments
- `n_nodes::Int`: Number of nodes in the graph
- `n_edges::Int`: Number of edges in the graph

# Returns
- `Graphs.SimpleGraph`: A random connected graph

# Raises
- `ArgumentError`: If the number of edges is less than n_nodes-1 (minimum for connectivity)
                  or greater than n_nodes*(n_nodes-1)/2 (maximum possible edges)
"""
function random_connected_graph(n_nodes::Int, n_edges::Int; rng::AbstractRNG=Random.default_rng())
    # Check if the number of edges is valid
    min_edges = n_nodes - 1  # Minimum edges for a connected graph
    max_edges = n_nodes * (n_nodes - 1) ÷ 2  # Maximum possible edges
    
    if n_edges < min_edges
        throw(ArgumentError("Number of edges must be at least $min_edges for a connected graph with $n_nodes nodes"))
    end
    
    if n_edges > max_edges
        throw(ArgumentError("Number of edges cannot exceed $max_edges for a graph with $n_nodes nodes"))
    end
    
    # Start with a uniform random tree to ensure connectivity
    # This uses the Prüfer sequence method to generate a uniform random tree
    @show n_nodes, n_edges
    G = uniform_tree(n_nodes, rng=rng)

    println("generated uniform tree.")
    
    # Calculate how many more edges we need to add
    edges_to_add = n_edges - (n_nodes - 1)
    
    if edges_to_add > 0
        # Get all possible edges that are not in the graph
        possible_edges = Tuple{Int, Int}[]
        for i in 1:n_nodes
            for j in (i+1):n_nodes
                if !has_edge(G, i, j)
                    push!(possible_edges, (i, j))
                end
            end
        end

        println("generated all possible edges.")
        
        # Randomly select the required number of additional edges
        shuffle!(rng, possible_edges)
        additional_edges = possible_edges[1:edges_to_add]
        
        # Add these edges to the graph
        for (src, dst) in additional_edges
            add_edge!(G, src, dst)
        end
    end
    
    return G
end

function randomized_history_with_tries(reference; max_tries = 100, rng::AbstractRNG=Random.default_rng())

    rs_joined = []
    for (i, parents) in enumerate(reference.parents_by_iteration)
        p1,p2 = parents
        n_nodes_to_merge = reference.n_nodes_to_merge_by_iteration[i]
        target_edges_lost = reference.n_edges_lost_by_iteration[i]

        @show i
        tries = 1
        while tries <= max_tries
            try
                @show tries
                tries += 1

                r1,r2 = random_connected_graph(nv(p1),ne(p1), rng=rng), random_connected_graph(nv(p2),ne(p2),rng=rng)

                r_joined = join_on_random_nodes_with_edge_loss_efficient(
                    r1,
                    r2,
                    n_nodes_to_merge=n_nodes_to_merge,
                    target_edges_lost=target_edges_lost,
                    rng=rng)
                
                push!(rs_joined,r_joined)
            catch
            else
                tries = max_tries+1
            end
        end

    end

    rs_joined

end

function randomized_history_no_edge_loss_constraint(reference; rng::AbstractRNG=Random.default_rng())

    rs_joined = []
    for (i, parents) in enumerate(reference.parents_by_iteration)
        p1,p2 = parents
        r1,r2 = random_connected_graph(nv(p1),ne(p1), rng=rng), random_connected_graph(nv(p2),ne(p2),rng=rng)
        n_nodes_to_merge = reference.n_nodes_to_merge_by_iteration[i]
        r_joined = join_on_random_nodes(
            r1,
            r2,
            n_nodes_to_merge=n_nodes_to_merge,
            rng=rng)
        push!(rs_joined,r_joined)
    end

    rs_joined

end

largest_graph_at_iter(gs,iter) = sort(gs[1:iter], by = x -> nv(x), rev = true)[1]

function append_results!(results, gs, id, gtype, rng_seed)
    for (iter, g) in enumerate(gs)
        g_largest = largest_graph_at_iter(gs, iter)
        d = Dict{Symbol,Any}()
        d[:id] =  id
        d[:iter] = iter
        d[:gtype] = gtype
        d[:rng_seed] = rng_seed 
        d[:nv_of_gs_largest_by_iteration] = nv(g_largest)
        d[:ne_of_gs_largest_by_iteration] = ne(g_largest)
        d[:mean_degree_of_gs_largest_by_iteration] = mean(degree(g_largest))
        d[:global_cc_of_gs_largest_by_iteration] = global_clustering_coefficient(g_largest)
        d[:diameter_of_gs_largest_by_iteration] = diameter(g_largest)
        d[:betweenness_centrality_of_gs_largest_by_iteration] = Analysis.mean_betweenness(g_largest)
        d[:algebraic_connectivity_of_gs_largest_by_iteration] = Analysis.algebraic_connectivity(g_largest)
        push!(results, d)
    end
    results
end

function main()

    results = []

    id=0

    for rng_seed in 3001:4000

        id+=1
        @show id
        reference = join_iteratively(
            [path_graph(2), path_graph(3)], 
            25, 
            n_nodes_to_merge = 1:2,
            p_force_largest=0.5, 
            rng=MersenneTwister(rng_seed), 
            collect_data=true
            )
    
        append_results!(
            results, 
            reference.gs_joined[3:end],
            id,
            :normal,
            rng_seed
            )

        gs_random_constrained = randomized_history_no_edge_loss_constraint(reference, rng=MersenneTwister(rng_seed))
        append_results!(
            results, 
            gs_random_constrained, 
            id, 
            :ER_assembled, 
            rng_seed
            )

        # id+=1
        # gs_random = randomized_history_no_edge_loss_constraint(reference, rng=MersenneTwister(rng_seed))
        # append_results!(
        #     results, 
        #     gs_random, 
        #     id, 
        #     :random_v_constrainted,
        #     rng_seed)

    end
    results
end

results = main()

# Create dataframe
df = DataFrame(results)

# Write to csv, replacing nothing values (which can't be written) with missing
CSV.write("randomized_history_1k_refs.csv", something.(df, missing))