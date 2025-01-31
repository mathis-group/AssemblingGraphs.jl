using AssemblingGraphs
using Graphs
using Statistics
using StatsBase
using Distributions
using DataFrames
using CSV

# Calculate and consolidate a variety of graph measures of the largest graph at each iteration
# ref_iter_max is the number of iterations in the reference trajectory
function dataframe_attributes(results, ref_iter_max)

    calculated_results = []
    for (j, jg) in enumerate(results)

        for (iter, g_largest) in enumerate(jg.gs_largest_by_iteration)
            d = Dict{Symbol,Any}()
            d[:id] =  jg.id
            d[:iter] = jg.steps_from_end === nothing ? iter : ref_iter_max-jg.steps_from_end+iter
            d[:p_force_largest] = jg.p_force_largest
            d[:n_nodes_to_merge] = jg.n_nodes_to_merge
            d[:steps_from_end] = jg.steps_from_end
            d[:merge_style] = jg.merge_style
            d[:rng_seed] = jg.rng_seed 
            d[:nv_of_gs_largest_by_iteration] = nv(g_largest)
            d[:ne_of_gs_largest_by_iteration] = ne(g_largest)
            d[:mean_degree_of_gs_largest_by_iteration] = mean(degree(g_largest))
            d[:spectral_gap_of_gs_largest_by_iteration] = AssemblingGraphs.spectral_gap(g_largest)
            push!(calculated_results, d)

        end
    end
    calculated_results
end

# Generate a reference trajectory
reference = AssemblingGraphs.join_iteratively_sweep(;
    gs = [[path_graph(2), path_graph(3)]],
    n_nodes_to_merge = 1:3,
    p_force_largest = 0.5,
    iterations = 25,
    rng_seed = 3141
    )

# Sweep other trajectories that diverge from the reference trajectory at steps_from_end
sweep = AssemblingGraphs.join_iteratively_control_sweep(
    gs=[reference[1].gs_joined],
    steps_from_end=[5,10,15,20];
    p_force_largest=1, 
    rng_seed = [i for i in 3121:3145],
    merge_style=[:unconstrained,:geq, 1:3]
    )

# For convenience set the reference trajectory to have a unique id
reference[1].id = 0

# Generate metrics 
reference_attributes = dataframe_attributes(reference, reference[1].iterations)
sweep_attributes = dataframe_attributes(sweep, reference[1].iterations)
        
# Create dataframe of both reference and sweep attributes
df = vcat(DataFrame(reference_attributes),DataFrame(sweep_attributes))

# Write to csv, replacing nothing values (which can't be written) with missing
CSV.write("contingency_sweep.csv", something.(df, missing))