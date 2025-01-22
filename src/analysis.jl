using Random
using Graphs
using StatsBase
using DrWatson
using Distributed

@kwdef mutable struct JoinedGraphs
    id::Integer
    gs::Vector{SimpleGraph{<:Integer}}
    n_nodes_to_merge::Union{Integer,Vector{Int},Nothing}
    max_nodes::Union{Integer,Nothing}
    join_by::Symbol
    iterations::Union{Integer,Nothing}
    rng_seed::Integer
    gs_joined::Vector{SimpleGraph{<:Integer}}
    gs_largest_by_iteration::Vector{SimpleGraph{<:Integer}}
    parents_by_iteration::Vector{Tuple{SimpleGraph{<:Integer}, SimpleGraph{<:Integer}}} ## This is the little graph that's
    n_edges_lost_by_iteration::Vector{Integer}
    n_nodes_to_merge_by_iteration::Vector{Integer}
    run_time = nothing
end

function join_iteratively_data_collection(
    gs;
    n_nodes_to_merge::Union{Integer,Vector,Nothing} = 1,
    max_nodes::Union{Integer,Nothing}=nothing,
    join_by=:random, 
    iterations = 50, 
    rng::AbstractRNG = Random.default_rng()
)

    gs_joined = deepcopy(gs)
    gs_largest_by_iteration = []
    parents_by_iteration = []
    n_edges_lost_by_iteration = []
    n_nodes_to_merge_by_iteration = []

    for i in 1:iterations
        g1, g2 = pick_two_random_graphs(gs_joined, join_by=join_by, rng=rng)
        join_node_arg = choose_n_nodes_to_merge(n_nodes_to_merge, rng=rng)
        if isnothing(join_node_arg)
            join_node_arg = sample(rng, choose_n_nodes_to_merge_range(g1, g2, max_nodes))
        end
        g_joined = join_on_random_nodes(g1, g2, n_nodes_to_merge=join_node_arg, rng=rng)
        push!(gs_joined, g_joined)
        push!(gs_largest_by_iteration, sort!(gs_joined, by = x -> nv(x), rev = true)[1])
        push!(parents_by_iteration, (g1,g2))
        push!(n_edges_lost_by_iteration, n_edges_lost(g1, g2, g_joined))
        push!(n_nodes_to_merge_by_iteration, join_node_arg)
    end

    gs_joined, gs_largest_by_iteration, parents_by_iteration, n_edges_lost_by_iteration, n_nodes_to_merge_by_iteration
end

# function join_iteratively_size_control(
#     gs;
#     depth=:end,
#     join_by=:random, 
#     iterations = 50, 
#     rng::AbstractRNG = Random.default_rng()
# )

#     for i in 1:iterations
        

#     gs_joined = deepcopy(gs)
#     gs_largest_by_iteration = []
#     parents_by_iteration = []
#     n_edges_lost_by_iteration = []
#     n_nodes_to_merge_by_iteration = []

#     for i in 1:iterations
#         g1, g2 = pick_two_random_graphs(gs_joined, join_by=join_by, rng=rng)
#         join_node_arg = choose_n_nodes_to_merge(n_nodes_to_merge, rng=rng)
#         if isnothing(join_node_arg)
#             join_node_arg = sample(rng, choose_n_nodes_to_merge_range(g1, g2, max_nodes))
#         end
#         g_joined = join_on_random_nodes(g1, g2, n_nodes_to_merge=join_node_arg, rng=rng)
#         push!(gs_joined, g_joined)
#         push!(gs_largest_by_iteration, sort!(gs_joined, by = x -> nv(x), rev = true)[1])
#         push!(parents_by_iteration, (g1,g2))
#         push!(n_edges_lost_by_iteration, n_edges_lost(g1, g2, g_joined))
#         push!(n_nodes_to_merge_by_iteration, join_node_arg)
#     end

#     gs_joined, gs_largest_by_iteration, parents_by_iteration, n_edges_lost_by_iteration, n_nodes_to_merge_by_iteration

# end

function join_iteratively_sweep(;
    gs = [[path_graph(2), path_graph(3)]],
    n_nodes_to_merge = [1,2,[1,2]],
    max_nodes = nothing,
    join_by = [:largest,:random],
    iterations = 50,
    rng_seed = [i for i in 3141:3150],
    time_sweep = false
)
    
    parameters = @dict gs n_nodes_to_merge max_nodes join_by iterations rng_seed
    @show parameters
    dict_list_params = dict_list(parameters)
    
    results = pmap(1:length(dict_list_params)) do id
        myrun = dict_list_params[id]
        
        run_time = nothing
        gs_joined = Vector{SimpleGraph{Int}}()
        gs_largest_by_iteration = Vector{SimpleGraph{Int}}()
        parents_by_iteration = Vector{Tuple{SimpleGraph{Int}, SimpleGraph{Int}}}()
        n_edges_lost_by_iteration = Vector{Int}()
        n_nodes_to_merge_by_iteration = Vector{Int}()
        
        if time_sweep
            run_time = @elapsed join_iteratively_data_collection(
                        myrun[:gs],
                        n_nodes_to_merge=myrun[:n_nodes_to_merge],
                        max_nodes=myrun[:max_nodes],
                        join_by=myrun[:join_by],
                        iterations=myrun[:iterations],
                        rng=MersenneTwister(myrun[:rng_seed]))
        else
            gs_joined, gs_largest_by_iteration, parents_by_iteration, n_edges_lost_by_iteration, n_nodes_to_merge_by_iteration = join_iteratively_data_collection(
                        myrun[:gs],
                        n_nodes_to_merge=myrun[:n_nodes_to_merge],
                        max_nodes=myrun[:max_nodes],
                        join_by=myrun[:join_by],
                        iterations=myrun[:iterations],
                        rng=MersenneTwister(myrun[:rng_seed]))
        end

        return JoinedGraphs(
            id = id,
            gs = myrun[:gs], 
            n_nodes_to_merge = myrun[:n_nodes_to_merge], 
            max_nodes = myrun[:max_nodes],
            join_by = myrun[:join_by], 
            iterations = myrun[:iterations],
            rng_seed = myrun[:rng_seed], 
            gs_joined = gs_joined, 
            gs_largest_by_iteration = gs_largest_by_iteration,
            parents_by_iteration = parents_by_iteration,
            n_edges_lost_by_iteration = n_edges_lost_by_iteration,
            n_nodes_to_merge_by_iteration = n_nodes_to_merge_by_iteration,
            run_time = run_time
        )
    end
    
    return results
end

function calculate_common_measures(
    results
    )

    calculated_results = []
    for (j, jg) in enumerate(results)

        # deg_distribution_of_gs_largest_at_last_iteration = degree(jg.gs_largest_by_iteration[end])
        # cc_distribution_of_gs_largest_at_last_iteration = local_clustering_coefficient(jg.gs_largest_by_iteration[end])
    
        for (iter, g_largest) in enumerate(jg.gs_largest_by_iteration)
            d = Dict{Symbol,Any}()
            d[:id] =  jg.id

            d[:iter] = iter
            d[:nv_of_gs_largest_by_iteration] = nv(g_largest)
            d[:ne_of_gs_largest_by_iteration] = ne(g_largest)
            
            d[:mean_degree_of_gs_largest_by_iteration] = mean(degree(g_largest))
            d[:mean_of_mean_degrees_of_gs_joined_by_iteration] = mean([mean(degree(g)) for g in reverse(jg.gs_joined)[1:iter+2]]) # ignore starting graphs so that it's the same length as the number of iterations
            # d[:deg_distribution_of_gs_largest_at_last_iteration] = deg_distribution_of_gs_largest_at_last_iteration

            d[:global_cc_of_gs_largest_by_iteration] = global_clustering_coefficient(g_largest)
            d[:mean_of_global_cc_of_gs_joined_by_iteration] = mean([global_clustering_coefficient(g) for g in reverse(jg.gs_joined)[1:iter+2]]) # ignore starting graphs so that it's the same length as the number of iterations
            # d[:cc_distribution_of_gs_largest_at_last_iteration] = cc_distribution_of_gs_largest_at_last_iteration

            push!(calculated_results, d)

        end
    end
    calculated_results
end

function calculate_last_iteration_distributions(
    results
    )

    calculated_results = []
    for (j, jg) in enumerate(results)
        d = Dict{Symbol,Any}()
        degrees = degree(jg.gs_largest_by_iteration[end])
        d[:id] =  jg.id
        d[:node] = collect(1:length(degrees))
        d[:deg_distribution_of_gs_largest_at_last_iteration] = degrees
        d[:cc_distribution_of_gs_largest_at_last_iteration] = local_clustering_coefficient(jg.gs_largest_by_iteration[end])
        push!(calculated_results, d)
    end
    calculated_results
end
    

## Plotting helper functions, currenly in the notebook only

# function get_markershape(jg)
#     if jg.n_nodes_to_merge == 1
#         return :circle
#     elseif jg.n_nodes_to_merge == 2
#         return :diamond
#     elseif jg.n_nodes_to_merge == [1,2]
#         return :cross
#     end
# end

# # function make_rng_seed_color_dict(jg)
# #     sorted_rngs = sort(collect(Set([jg.rng_seed for jg in results])))
# #     mycolors = distinguishable_colors(length(sorted_rngs))
# #     rng_seed_2_color = Dict()
# #     for (j, rng_seed) in enumerate(sorted_rngs)
# #         rng_seed_2_color[rng_seed] = mycolors[j]
# #     end
# #     rng_seed_2_color
# # end

# function get_color(jg)
#     if jg.join_by==:largest
#         largest_colors = cgrad(:berlin,7,categorical=true)[5:7]
#     elseif jg.join_by == :random
#         largest_colors = reverse(cgrad(:berlin,7,categorical=true)[1:3])
#     end 

#     if jg.n_nodes_to_merge == 1
#         return largest_colors[1]
#     elseif jg.n_nodes_to_merge == 2
#         return largest_colors[2]
#     elseif jg.n_nodes_to_merge == [1,2]
#         return largest_colors[3]
#     end

# end

# function get_mean_degrees_by_iteration(results)
#     id_2_mean_deg = Dict()
#     for jg in results
#         id_2_mean_deg[jg.id] = [mean(degree(g)) for g in jg.gs_largest_by_iteration]
#     end
#     id_2_mean_deg
# end

# function get_mean_degrees_of_gs_joined_iteration(results)
#     id_2_mean_deg = Dict()
#     for jg in results
#         id_2_mean_deg[jg.id] = [mean([mean(degree(g)) for g in reverse(jg.gs_joined)[1:i]]) for i in 1:length(jg.gs_joined)]
#     end
#     id_2_mean_deg
# end

# function get_label(jg, all_labels)
#     label = "n_nodes_to_merge=$(jg.n_nodes_to_merge), join_by=$(jg.join_by)"
#     if label in Set(all_labels)
#         return ""
#     else
#         return label
#     end

# end