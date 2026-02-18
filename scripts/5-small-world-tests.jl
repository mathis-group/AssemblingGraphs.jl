using Pkg
Pkg.activate(".")
using AssemblingGraphs
using Graphs
using Random
using CSV
using StatsBase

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
Perform a Maslov-Sneppen random rewiring.

- `g`: original graph
- `niter`: approximate number of rewires per edge
- returns: new graph with preserved degree sequence
"""
function random_reference(g::Graphs.SimpleGraph, niter::Int)
    G = Graph(g)  # copy
    nedges = ne(G)
    trials = niter * nedges
    verts = collect(vertices(G))
    
    for _ in 1:trials
        g_edges = collect(edges(G))
        # pick two random edges
        es = sample(g_edges, 2)
        if length(es) < 2
            continue
        end
        
        u1, v1 = es[1].src, es[1].dst
        u2, v2 = es[2].src, es[2].dst
        
        if length(unique([u1,v1,u2,v2])) != 4
            continue
        end
        # new rewiring endpoints
        if !has_edge(G, u1, v2) && !has_edge(G, u2, v1)
            rem_edge!(G, u1, v1)
            rem_edge!(G, u2, v2)
            add_edge!(G, u1, v2)
            add_edge!(G, u2, v1)
        end
    end
    return G
end

# -------------------------------------------
# 3) Sigma and Omega Implementations (Julia)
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

    return (C/Cr) / (L/Lr)
end

"""
Compute small-world coefficient omega.
- `niter`: rewiring for random and lattice references
- `nrand`: samples
"""
function smallworld_omega(
    g::Graphs.SimpleGraph;
    niter::Int=5,
    nrand::Int=10
)
    # Random path lengths
    Lrs = Float64[]
    Cl_max = global_clustering_coefficient(g)

    for _ in 1:nrand
        Gr = random_reference(g, niter*2)
        push!(Lrs, avg_shortest_path_length(Gr))
    end

    Lr = mean(Lrs)
    C = global_clustering_coefficient(g)
    L = avg_shortest_path_length(g)

    return (Lr / L) - (C / Cl_max)
end


using Graphs

g = watts_strogatz(100, 4, 0.1)  # example small-world
σ = smallworld_sigma(g, niter=50, nrand=5)

println("sigma = ", σ)