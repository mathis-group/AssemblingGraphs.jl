using Pkg
Pkg.activate(".")
using AssemblingGraphs
using Graphs
using Random
using CSV
using Statistics
using StatsBase
using Distributions
using DataFrames
using Base.Threads

Random.seed!(137)

seed_1 = [path_graph(2), path_graph(3)]
p_force_largest = 0.75
n_nodes_to_merge = 1:2

function configuration_model_connected(degree_sequence::Vector{Int})
    N = length(degree_sequence)

    # Step 1: Check for sum condition (must be even for valid stub pairing)
    if sum(degree_sequence) % 2 != 0
        error("Degree sequence sum must be even.")
    end

    # Step 2: Generate stub list
    stubs = vcat([fill(i, degree_sequence[i]) for i in 1:N]...)
    shuffle!(stubs)  # Randomize stub connections

    # Step 3: Pair up stubs to create edges
    edges = Set{Tuple{Int,Int}}()
    for i in 1:2:length(stubs)-1
        u, v = stubs[i], stubs[i+1]
        if u != v  # Avoid self-loops initially
            push!(edges, (u, v))
            push!(edges, (v, u))  # Undirected graph
        end
    end

    G = SimpleGraph(N)
    for (u, v) in edges
        add_edge!(G, u, v)
    end

    # Step 4: Check if graph is connected
    components = connected_components(G)
    if length(components) == 1
        return G  # Already connected
    end

    # Step 5: Merge disconnected components by rewiring
    largest_component = components[argmax(length.(components))]

    for comp in components
        if comp == largest_component
            continue
        end

        # Pick a random node from small component
        u = rand(comp)
        # Pick a random node from the largest component
        v = rand(largest_component)

        # Add a new edge connecting them
        add_edge!(G, u, v)
        push!(edges, (u, v))
        push!(edges, (v, u))

        # Update largest component
        union!(largest_component, comp)
    end

    # Step 6: Remove redundant edges while preserving connectivity
    for (u, v) in edges
        if degree(G, u) > degree_sequence[u] || degree(G, v) > degree_sequence[v]
            rem_edge!(G, u, v)
            if !is_connected(G)  # Ensure we don't disconnect the graph
                add_edge!(G, u, v)
            end
        end
    end

    return G
end

function generate_configuration_graphs(my_graph, N)
    degs = degree(my_graph)
    random_graphs = repeat([SimpleGraph(1, 0)], N)
    for i ∈ 1:N
        random_graphs[i] = configuration_model_connected(degs)
    end

    return largest_connected_component.(random_graphs)
end

function generate_ER_graphs(my_graph, N)
    n = nv(my_graph)
    e = ne(my_graph)
    random_graphs = repeat([SimpleGraph(1, 0)], N)
    for i in 1:N
        random_graphs[i] = erdos_renyi(n, e)
    end
    return largest_connected_component.(random_graphs)
end

function get_p_val(random_data, true_data)
    # @show random_data
    my_ecdf = ecdf(random_data)
    return my_ecdf(true_data)
end

function mean_betweenness(my_graph)
    N = nv(my_graph)
    return sum(betweenness_centrality(my_graph)/N)
end

function algebraic_connectivity(my_graph)

    l_spec = Graphs.LinAlg.laplacian_spectrum(my_graph)
    return l_spec[2]
end


"""
    largest_connected_component(g::Graph) -> Graph

Returns the largest connected component of the given graph `g` as a new subgraph.
"""
function largest_connected_component(g::Graph)
    components = connected_components(g)
    largest_comp = findmax(length.(components))[2]  # Fix here
    return induced_subgraph(g, components[largest_comp])[1]
end

function generate_graphs(seed_1, N_joins, N_controls)
    my_g = join_iteratively(seed_1, N_joins, p_force_largest=p_force_largest)[end]
    rand_configs = generate_configuration_graphs(my_g, N_controls)
    f_configs_connected = sum(is_connected.(rand_configs)) / length(rand_configs)

    rand_ER = generate_ER_graphs(my_g, N_controls)
    f_er_connected = sum(is_connected.(rand_ER)) / length(rand_ER)

    return my_g, rand_configs, rand_ER, f_configs_connected, f_er_connected
end

function compute_statistics(graphs, my_g, measure_func, measure_name; full_dist::Bool=false)
    configs, er = graphs
    stat_configs = measure_func.(configs)
    stat_er = measure_func.(er)
    stat_true = measure_func(my_g)

    p_configs = get_p_val(stat_configs, stat_true)
    p_er = get_p_val(stat_er, stat_true)
    if full_dist == false
        return (p_configs, p_er, stat_true, mean(stat_configs), std(stat_configs), mean(stat_er), std(stat_er), measure_name)
    else
        return (p_configs, p_er, stat_true, stat_configs, stat_er, measure_name)
    end
end

function run_experiment(m, seed_1, N_joins, N_controls)
    # Generate Graphs
    my_g, rand_configs, rand_ER, f_configs_connected, f_er_connected = generate_graphs(seed_1, N_joins, N_controls)

    # List of measures to compute
    measures = [
        (global_clustering_coefficient, "Clustering Coefficient"),
        (mean_betweenness, "Betweenness Centrality"),
        (algebraic_connectivity, "Connectivity"),
        (diameter, "Diameter"),
        #(assortativity, "Assortativity")
    ]

    results = []

    for (measure_func, measure_name) in measures
        p_configs, p_er, stat_true, mean_configs, std_configs, mean_er, std_er, measure_name = compute_statistics(
            (rand_configs, rand_ER), my_g, measure_func, measure_name
        )

        push!(results, (m, p_configs, stat_true, mean_configs, std_configs, measure_name, "Configuration", f_configs_connected))
        push!(results, (m, p_er, stat_true, mean_er, std_er, measure_name, "ER", f_er_connected))
    end
    @show "Returning Result"
    return results
end

function full_dist_single_experiment(m, seed_1, N_joins, N_controls)
    # Generate Graphs
    my_g, rand_configs, rand_ER, f_configs_connected, f_er_connected = generate_graphs(seed_1, N_joins, N_controls)

    # List of measures to compute
    measures = [
        (global_clustering_coefficient, "Clustering Coefficient"),
        (mean_betweenness, "Betweenness Centrality"),
        (algebraic_connectivity, "Connectivity"),
        (diameter, "Diameter"),
        #(assortativity, "Assortativity")
    ]

    results = []

    for (measure_func, measure_name) in measures
        p_configs, p_er, stat_true, config_dist, er_dist, measure_name = compute_statistics(
            (rand_configs, rand_ER), my_g, measure_func, measure_name; full_dist=true
        )

        push!(results, (m, p_configs, stat_true, config_dist, measure_name, "Configuration", f_configs_connected))
        push!(results, (m, p_er, stat_true, er_dist, measure_name, "ER", f_er_connected))
    end

    return results
end

function format_experiment_results(results)
    expanded_results = []

    for (m, p_val, stat_true, stat_dist, measure_name, control_model, f_connected) in results
        for (replicate, stat_value) in enumerate(stat_dist)
            push!(expanded_results, (
                m, replicate, p_val, stat_true, stat_value, measure_name, control_model, f_connected
            ))
        end
    end

    # Convert to DataFrame (one row per statistic)
    return DataFrame(
        experiment=[r[1] for r in expanded_results],
        replicate=[r[2] for r in expanded_results],  # Tracks which entry in the distribution
        test_stat=[r[4] for r in expanded_results],
        stat_value=[r[5] for r in expanded_results],  # Individual statistic from the ensemble
        measure=[r[6] for r in expanded_results],
        control_model=[r[7] for r in expanded_results],
        f_connected=[r[8] for r in expanded_results]
    )
end


# Parallel Execution
N_repeats = 1000
N_joins = 25
N_controls = 1000

res = full_dist_single_experiment(1, seed_1, 25, 1000)
df = format_experiment_results(res)
CSV.write("single_randomization_data.csv", df)

# @time begin
# all_results = Vector{Tuple}()  # Collect all results

# @threads :greedy for m in 1:N_repeats
#     append!(all_results, run_experiment(m, seed_1, N_joins, N_controls))
# end

# # Convert to DataFrame
# all_compare_data = DataFrame(
#     N=[r[1] for r in all_results],
#     p_val=[r[2] for r in all_results],
#     test_stat=[r[3] for r in all_results],
#     mean_stat=[r[4] for r in all_results],
#     std_stat = [r[5] for r in all_results],
#     measure=[r[6] for r in all_results],
#     control_model=[r[7] for r in all_results],
#     f_connected=[r[8] for r in all_results]
# )
# CSV.write("p_val_mixing_data.csv", all_compare_data)
# end
# # Save to CSV

