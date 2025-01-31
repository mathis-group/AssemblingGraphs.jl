using AssemblingGraphs
using Graphs
using Random
using CSV
using Statistics
using StatsBase
using Distributions
using DataFrames

seed_1 = [path_graph(2), path_graph(3)]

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

    return random_graphs
end

function generate_ER_graphs(my_graph, N)
    n = nv(my_graph)
    e = ne(my_graph)
    random_graphs = repeat([SimpleGraph(1, 0)], N)
    for i in 1:N
        random_graphs[i] = erdos_renyi(n, e)
    end
    return random_graphs
end

function get_p_val(random_data, true_data)
    my_ecdf = ecdf(random_data)
    return my_ecdf(true_data)
end

Ns = []
p_vals = []
test_stats = []
mean_stats = []
measures = []
control_modes = []
f_connected = []

N_repeats = 25
N_joins = 30
N_controls = 50

for m in 1:N_repeats
    # Get Assembled Graph
    my_g = join_iteratively(seed_1, N_joins, p_force_largest=0.5, n_nodes_to_merge=1:3)[end]
    # Get Controls
    rand_configs = generate_configuration_graphs(my_g, N_controls)
    f_configs_connected = sum(is_connected.(rand_configs)) / length(rand_configs)
    #rand_configs = getindex.(connected_components.(rand_configs),1)
    rand_ER = generate_ER_graphs(my_g, N_controls)
    f_er_connected = sum(is_connected.(rand_ER)) / length(rand_ER)
    #rand_ER = getindex.(connected_components.(rand_ER), 1)

    # Clustering Coefficient
    c_configs = global_clustering_coefficient.(rand_configs)
    c_er = global_clustering_coefficient.(rand_ER)
    c_true = global_clustering_coefficient(my_g)

    p_c_configs = get_p_val(c_configs, c_true)
    push!(Ns, m)

    push!(p_vals, p_c_configs)
    push!(test_stats, c_true)
    push!(mean_stats, mean(c_configs))
    push!(measures, "Clustering Coefficient")
    push!(control_modes, "Configuration")
    push!(f_connected, f_configs_connected)
    p_c_er = get_p_val(c_er, c_true)
    push!(Ns, m)
    push!(p_vals, p_c_er)
    push!(test_stats, c_true)
    push!(mean_stats, mean(c_er))
    push!(measures, "Clustering Coefficient")
    push!(f_connected, f_er_connected)
    push!(control_modes, "ER")

    # Betweeness Centrality 
    b_configs = AssemblingGraphs.mean_betweenness.(rand_configs)
    b_er = AssemblingGraphs.mean_betweenness.(rand_ER)
    b_true = AssemblingGraphs.mean_betweenness(my_g)

    p_b_configs = get_p_val(b_configs, b_true)
    push!(Ns, m)
    push!(p_vals, p_b_configs)
    push!(test_stats, b_true)
    push!(mean_stats, mean(b_configs))
    push!(measures, "Betweeness Centrality")
    push!(f_connected, f_configs_connected)

    push!(control_modes, "Configuration")

    p_b_er = get_p_val(b_er, b_true)
    push!(Ns, m)
    push!(p_vals, p_b_er)
    push!(test_stats, b_true)
    push!(mean_stats, mean(b_er))
    push!(measures, "Betweeness Centrality")
    push!(f_connected, f_er_connected)

    push!(control_modes, "ER")

    # Spectral Gap
    f_configs = AssemblingGraphs.algebraic_connectivity.(rand_configs)
    f_er = AssemblingGraphs.algebraic_connectivity.(rand_ER)
    f_true = AssemblingGraphs.algebraic_connectivity(my_g)

    p_f_configs = get_p_val(f_configs, f_true)
    push!(Ns, m)
    push!(p_vals, p_f_configs)
    push!(mean_stats, mean(f_configs))
    push!(test_stats, f_true)
    push!(measures, "Connectivity")
    push!(control_modes, "Configuration")
    push!(f_connected, f_configs_connected)


    p_f_er = get_p_val(f_er, f_true)
    push!(Ns, m)
    push!(p_vals, p_f_er)
    push!(test_stats, f_true)
    push!(mean_stats, mean(f_er))
    push!(measures, "Connectivity")
    push!(f_connected, f_er_connected)

    push!(control_modes, "ER")
end

all_compare_data = DataFrame(N=Ns,
    p_val=p_vals,
    test_stat=test_stats,
    mean_stat=mean_stats,
    measure=measures,
    control_model=control_modes,
    f_connected=f_connected)

CSV.write("mixing_data.csv", all_compare_data)