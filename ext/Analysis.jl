# ext/Analysis.jl
module Analysis # Should be same name as the file (just like a normal package)

using AssemblingGraphs
using Random
using Graphs
using StatsBase
using DrWatson
using Distributed
using GraphIO 
using CodecZlib
using ParserCombinator

export JoinedGraphs,
    join_iteratively_sweep,
    join_iteratively_control_sweep,
    calculate_common_measures,
    calculate_last_iteration_distributions,
    spectral_gap,
    algebraic_connectivity,
    mean_betweenness

@kwdef mutable struct JoinedGraphs
    id::Integer
    gs::Vector{SimpleGraph{<:Integer}}
    n_nodes_to_merge::Union{Integer,Vector{Int},Nothing,UnitRange} = nothing
    steps_from_end::Union{Integer,Nothing} = nothing
    merge_style::Union{Integer,Vector,UnitRange,Symbol,Nothing} = nothing
    p_force_largest::Real
    iterations::Union{Integer,Nothing} = nothing
    rng_seed::Integer
    gs_joined::Vector{SimpleGraph{<:Integer}}
    gs_largest_by_iteration::Vector{SimpleGraph{<:Integer}}
    parents_by_iteration::Vector{Tuple{SimpleGraph{<:Integer}, SimpleGraph{<:Integer}}} ## This is the little graph that's
    n_edges_lost_by_iteration::Vector{Integer}
    n_nodes_to_merge_by_iteration::Vector{Integer}
    run_time = nothing
end

function AssemblingGraphs.join_iteratively_sweep(;
    gs::Vector{Vector{SimpleGraph{Int64}}} = [[path_graph(2), path_graph(3)]],
    n_nodes_to_merge::Union{AbstractVector{Int}, UnitRange, Int} = [1,2,[1,2], 1:3],
    p_force_largest::Union{Real, AbstractVector{<:Real}} = [1.0,0.0],
    iterations::Int = 50,
    rng_seed::Union{Int, AbstractVector{<:Integer}, Nothing} = [i for i in 3141:3150],
    time_sweep::Bool = false,
)
    
    parameters = @dict gs n_nodes_to_merge p_force_largest iterations rng_seed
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
            run_time = @elapsed join_iteratively(
                        myrun[:gs],
                        myrun[:iterations],
                        p_force_largest=myrun[:p_force_largest],
                        n_nodes_to_merge=myrun[:n_nodes_to_merge],
                        rng=MersenneTwister(myrun[:rng_seed]),
                        collect_data=true)
        else
            gs_joined, gs_largest_by_iteration, parents_by_iteration, n_edges_lost_by_iteration, n_nodes_to_merge_by_iteration = join_iteratively(
                        myrun[:gs],
                        myrun[:iterations],
                        p_force_largest=myrun[:p_force_largest],
                        n_nodes_to_merge=myrun[:n_nodes_to_merge],
                        rng=MersenneTwister(myrun[:rng_seed]),
                        collect_data=true)
        end

        return JoinedGraphs(
            id = id,
            gs = myrun[:gs], 
            n_nodes_to_merge = myrun[:n_nodes_to_merge], 
            p_force_largest = myrun[:p_force_largest], 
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

# join_iteratively_control(
#     gs_reference,
#     steps_from_end; # when to diverge from gs_reference 
#     p_force_largest::Real=0,
#     rng::AbstractRNG = Random.default_rng(),
#     merge_style=:unconstrained,
#     collect_data::Bool=false

function AssemblingGraphs.join_iteratively_control_sweep(;
    gs = [[path_graph(2), path_graph(3)]],
    steps_from_end = [5,1],
    p_force_largest = [1,0],
    rng_seed = [i for i in 3141:3150],
    merge_style = [:unconstrained],
    time_sweep = false
)
    
    parameters = @dict gs steps_from_end p_force_largest rng_seed merge_style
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
            run_time = @elapsed join_iteratively_control(
                        myrun[:gs],
                        myrun[:steps_from_end],
                        p_force_largest=myrun[:p_force_largest],
                        rng=MersenneTwister(myrun[:rng_seed]),
                        merge_style=myrun[:merge_style],
                        collect_data=true)
        else
            gs_joined, gs_largest_by_iteration, parents_by_iteration, n_edges_lost_by_iteration, n_nodes_to_merge_by_iteration = join_iteratively_control(
                        myrun[:gs],
                        myrun[:steps_from_end],
                        p_force_largest=myrun[:p_force_largest],
                        rng=MersenneTwister(myrun[:rng_seed]),
                        merge_style=myrun[:merge_style],
                        collect_data=true)
        end

        return JoinedGraphs(
            id = id,
            gs = myrun[:gs], 
            steps_from_end = myrun[:steps_from_end], 
            p_force_largest = myrun[:p_force_largest], 
            rng_seed = myrun[:rng_seed], 
            merge_style = myrun[:merge_style], 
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
            d[:p_force_largest] = jg.p_force_largest
            d[:n_nodes_to_merge] = jg.n_nodes_to_merge

            d[:iter] = iter
            d[:nv_of_gs_largest_by_iteration] = nv(g_largest)
            d[:ne_of_gs_largest_by_iteration] = ne(g_largest)
            
            d[:mean_degree_of_gs_largest_by_iteration] = mean(degree(g_largest))
            d[:mean_of_mean_degrees_of_gs_joined_by_iteration] = mean([mean(degree(g)) for g in reverse(jg.gs_joined)[1:iter+2]]) # ignore starting graphs so that it's the same length as the number of iterations
            # d[:deg_distribution_of_gs_largest_at_last_iteration] = deg_distribution_of_gs_largest_at_last_iteration

            d[:global_cc_of_gs_largest_by_iteration] = global_clustering_coefficient(g_largest)
            d[:mean_of_global_cc_of_gs_joined_by_iteration] = mean([global_clustering_coefficient(g) for g in reverse(jg.gs_joined)[1:iter+2]]) # ignore starting graphs so that it's the same length as the number of iterations
            # d[:cc_distribution_of_gs_largest_at_last_iteration] = cc_distribution_of_gs_largest_at_last_iteration
            
            # d[:spectral_gap_of_gs_largest_by_iteration] = spectral_gap(g_largest)
            # d[:mean_betweeness_of_gs_largest_by_iteration] = mean_betweenness(g_largest)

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
        last_iteration = jg.gs_largest_by_iteration[end]
        d[:id] = jg.id
        d[:p_force_largest] = jg.p_force_largest
        d[:n_nodes_to_merge] = jg.n_nodes_to_merge

        d[:nv_of_gs_largest_by_iteration] = nv(last_iteration)
        d[:ne_of_gs_largest_by_iteration] = ne(last_iteration)

        d[:mean_degree_of_gs_largest_by_iteration] = mean(degree(last_iteration))
        
        d[:global_cc_of_gs_largest] = global_clustering_coefficient(last_iteration)
        
        d[:spectral_gap_of_gs_largest] = spectral_gap(last_iteration)
        d[:algebraic_connectivity_of_gs_largest] = algebraic_connectivity(last_iteration)

        push!(calculated_results, d)
    end
    calculated_results
end

function AssemblingGraphs.spectral_gap(my_graph::SimpleGraph{Int64})
    adj_spec = Graphs.LinAlg.adjacency_spectrum(my_graph)
    delta = (adj_spec[end] - adj_spec[end-1])/adj_spec[end]
    return delta
end

function algebraic_connectivity(my_graph)
    l_spec = Graphs.LinAlg.laplacian_spectrum(my_graph)
    return l_spec[2]
end

function mean_betweenness(my_graph)
    n = nv(my_graph)
    sum(betweenness_centrality(my_graph)) / n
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

end # module