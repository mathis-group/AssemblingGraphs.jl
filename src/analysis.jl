using Random
using Graphs
using StatsBase
using DrWatson

@kwdef mutable struct JoinedGraphs
    id::Integer
    gs::Vector{SimpleGraph{Int64}}
    n_nodes_to_merge::Union{Int,Vector{Int}}
    join_by::Symbol
    iterations::Int
    rng_seed::Int
    gs_joined::Vector{SimpleGraph{Int64}}
    gs_largest_by_iteration::Vector{SimpleGraph{Int64}}
    parents_by_iteration::Vector{Tuple{SimpleGraph{Int64}, SimpleGraph{Int64}}} ## This is the little graph that's
    parents_are_neighbors::Vector{Bool}
    run_time = nothing
end

function join_iteratively_save_largest(
    gs, 
    n_nodes_to_merge::Union{Integer,Vector} = 1; 
    join_by=:random, 
    iterations = 50, 
    rng::AbstractRNG = Random.default_rng()
)

    gs_joined = deepcopy(gs)
    gs_largest_by_iteration = []
    parents_by_iteration = []
    parents_are_neighbors = []

    for i in 1:iterations
        n_nodes_to_merge isa Vector && (chosen_n_nodes = sample(rng, n_nodes_to_merge))
        n_nodes_to_merge isa Integer && (chosen_n_nodes = copy(n_nodes_to_merge))
        g1, g2 = pick_two_random_graphs(gs_joined, join_by=join_by, rng=rng)
        g1_join_nodes = sample(rng, 1:nv(g1), chosen_n_nodes, replace=false)
        g2_join_nodes = sample(rng, 1:nv(g2), chosen_n_nodes, replace=false)
        join_node_tuples = [(g1_join_nodes[j], g2_join_nodes[j]) for j in 1:chosen_n_nodes]

        push!(gs_joined, join_on_nodes(g1, g2, join_node_tuples))
        push!(gs_largest_by_iteration, sort!(gs_joined, by = x -> nv(x), rev = true)[1])
        push!(parents_by_iteration, (g1,g2))
        push!(parents_are_neighbors, both_node_pairs_are_neighbors(g1, g2, g1_join_nodes, g2_join_nodes))
    end

    gs_joined, gs_largest_by_iteration, parents_by_iteration, parents_are_neighbors
end

function join_sweep(
    gs = [[path_graph(2), path_graph(3)]],
    n_nodes_to_merge = [1,2,[1,2]],
    join_by = [:largest,:random],
    iterations = 50,
    rng_seed = [i for i in 3141:3150],
    time_sweep = false
)
    
    parameters = @dict gs n_nodes_to_merge join_by iterations rng_seed
    results = JoinedGraphs[]
    for (id, myrun) in enumerate(dict_list(parameters))

        if time_sweep
            run_time = @elapsed join_iteratively_save_largest(
                        myrun[:gs],
                        myrun[:n_nodes_to_merge],
                        join_by=myrun[:join_by],
                        iterations=myrun[:iterations],
                        rng=MersenneTwister(myrun[:rng_seed]))
        else
            gs_joined, gs_largest_by_iteration, parents_by_iteration, parents_are_neighbors = join_iteratively_save_largest(
                        myrun[:gs],
                        myrun[:n_nodes_to_merge],
                        join_by=myrun[:join_by],
                        iterations=myrun[:iterations],
                        rng=MersenneTwister(myrun[:rng_seed]))
            run_time = nothing
        end

        push!(results, JoinedGraphs(
            id = id,
            gs = myrun[:gs], 
            n_nodes_to_merge = myrun[:n_nodes_to_merge], 
            join_by = myrun[:join_by], 
            iterations = myrun[:iterations],
            rng_seed = myrun[:rng_seed], 
            gs_joined = gs_joined, 
            gs_largest_by_iteration = gs_largest_by_iteration,
            parents_by_iteration = parents_by_iteration,
            parents_are_neighbors = parents_are_neighbors,
            run_time = run_time
            )
        )
    end
    results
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