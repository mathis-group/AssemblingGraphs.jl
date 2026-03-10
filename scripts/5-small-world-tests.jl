using Pkg
Pkg.activate(".")
using AssemblingGraphs
using Graphs
using Random
using CSV
using StatsBase
using DataFrames

# ------------------
# 1) Metrics Helpers
# ------------------

# Average shortest path length
function avg_shortest_path_length(g::Graphs.AbstractGraph)
    n = nv(g)
    if n < 2
        return 0.0
    end
    total = 0.0
    count = 0
    for u in vertices(g)
        dists = dijkstra_shortest_paths(g, u).dists
        for v in vertices(g)
            if u != v && isfinite(dists[v])
                total += dists[v]
                count += 1
            end
        end
    end
    return total / count
end

# -------------------------
# 2) Random Graph Rewiring
# -------------------------

"""
Perform a Maslov-Sneppen random rewiring (adapted from NetworkX).

- `g`: original undirected graph (>= 4 nodes, >= 2 edges)
- `niter`: approximate number of rewires per edge
- `connectivity`: if true, revert any swap that disconnects the graph
- `rng`: RNG or integer seed
- returns: new graph with preserved degree sequence
"""
function random_reference(g::Graphs.SimpleGraph, niter::Int=1;
                          connectivity::Bool=true, rng=Random.GLOBAL_RNG)
    nnodes = nv(g)
    nedges = ne(g)

    if nnodes < 4
        throw(ArgumentError("Graph has fewer than four nodes."))
    end
    if nedges < 2
        throw(ArgumentError("Graph has fewer than two edges."))
    end

    rng_used = rng isa Integer ? MersenneTwister(rng) : rng

    G = Graph(g)  # copy

    degs = degree(G)

    niter_total = niter * nedges
    ntries = Int(floor(nnodes * nedges / (nnodes * (nnodes - 1) / 2)))

    for _ in 1:niter_total
        n = 0
        while n < ntries
            # pick two source nodes weighted by degree
            ai, ci = sample(rng_used, 1:nnodes, Weights(degs), 2, replace=true)
            if ai == ci
                n += 1
                continue
            end

            neigh_a = collect(neighbors(G, ai))
            neigh_c = collect(neighbors(G, ci))
            if isempty(neigh_a) || isempty(neigh_c)
                n += 1
                continue
            end

            b = rand(rng_used, neigh_a)
            d = rand(rng_used, neigh_c)

            # all four vertices must be distinct
            if length(Set([ai, b, ci, d])) != 4
                n += 1
                continue
            end

            # no parallel edges
            if !has_edge(G, ai, d) && !has_edge(G, ci, b)
                add_edge!(G, ai, d)
                add_edge!(G, ci, b)
                rem_edge!(G, ai, b)
                rem_edge!(G, ci, d)

                # Maintain connectivity if required
                if connectivity && length(connected_components(G)) != 1
                    # revert
                    rem_edge!(G, ai, d)
                    rem_edge!(G, ci, b)
                    add_edge!(G, ai, b)
                    add_edge!(G, ci, d)
                    n += 1
                    continue
                end

                break  # successful swap
            end
            n += 1
        end
    end

    return G
end

# -------------------------------------------
# 3) Sigma Implementation
# -------------------------------------------

"""
Compute small-world coefficient sigma.
- `niter`: rewiring per edge for random references
- `nrand`: number of random graph samples
"""
function smallworld_sigma(
    g::Graphs.SimpleGraph;
    niter::Int=100,
    nrand::Int=10
)
    C = global_clustering_coefficient(g)
    L = avg_shortest_path_length(g)

    Crs = Float64[]
    Lrs = Float64[]

    for _ in 1:nrand
        Gr = random_reference(g, niter)
        push!(Crs, global_clustering_coefficient(Gr))
        push!(Lrs, avg_shortest_path_length(Gr))
    end

    Cr = mean(Crs)
    Lr = mean(Lrs)

    if C == 0
        println("Warning: Clustering coefficient is zero.")
    elseif Lr == 0
        println("Warning: Random graph has zero average shortest path length.")
    end
    return (C/Cr) / (L/Lr), C, L
end



Random.seed!(1337)

N_replicates = 100
rows = Vector{NamedTuple}(undef, N_replicates)

Threads.@threads for i in 1:N_replicates

    println("Replicate $i / $N_replicates")
    # Sample across different joins
    j = rand(15:30)

    # Generate a graph
    reference = join_iteratively(
            [path_graph(2), path_graph(3)],
            25,
            n_nodes_to_merge = 1:3,
            p_force_largest=0.5)
    g = reference[end]

    # Get the number of nodes and edges for this graph
    n_nodes = nv(g)
    n_edges = ne(g)
    # Compute sigma
    sigma_val, C, L = smallworld_sigma(g, niter=100, nrand=50)
    # Get random reference graph
    g_er = erdos_renyi(n_nodes, n_edges)
    sigma_er, C_er, L_er = smallworld_sigma(g_er, niter=100, nrand=50)

    rows[i] = (replicate=i, sigma=sigma_val, N_joins=j, sigma_er=sigma_er, N_nodes=n_nodes, N_edges=n_edges, C=C, L=L)
end

results = DataFrame(rows)
CSV.write("small_world_results.csv", results)

