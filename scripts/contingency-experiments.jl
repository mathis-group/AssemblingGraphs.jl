using DrWatson
using Distributed
using AssemblingGraphs
using Graphs
using DataFrames
using CSV
using StatsBase


"""
    add_tminus_one_iteration_to_control_data!(reference, sweep)

Add data from the reference trajectory to the beginning of each control trajectory in the sweep.

For each control trajectory in `sweep`, this function prepends the corresponding data from the
reference trajectory at time T-1 (where T is when the control trajectory diverges from the reference).
This ensures that control trajectories include the state immediately before their divergence point.

# Arguments
- `reference`: Vector containing a single reference trajectory
- `sweep`: Vector of control trajectories that diverge from the reference trajectory

# Fields Modified
The following fields are modified for each trajectory in `sweep`:
- `:gs_largest_by_iteration`: Largest graph components
- `:parents_by_iteration`: Parent node information
- `:n_edges_lost_by_iteration`: Number of edges lost
- `:n_nodes_to_merge_by_iteration`: Number of nodes merged

# Note
The function modifies the input `sweep` trajectories in-place (hence the `!` suffix).
Each trajectory in `sweep` must have a `steps_from_end` field indicating when it diverges
from the reference trajectory.

# Example
```julia
reference = AssemblingGraphs.join_iteratively_sweep(iterations=25)

sweep = AssemblingGraphs.join_iteratively_control_sweep(steps_from_end=[5,10])

add_tminus_one_iteration_to_control_data!(reference, sweep)
```
"""
function add_tminus_one_iteration_to_control_data!(
    reference,
    sweep
)

    keys_to_modify = [:gs_largest_by_iteration,
        :parents_by_iteration,
        :n_edges_lost_by_iteration,
        :n_nodes_to_merge_by_iteration,]

    for i in sweep
        ref_start_idx = reference[1].iterations - i.steps_from_end
        for k in keys_to_modify
            ref_value = getproperty(reference[1], k)[ref_start_idx]
            pushfirst!(getproperty(i, k), ref_value)
        end 
    end 

end

# Calculate and consolidate a variety of graph measures of the largest graph at each iteration
# ref_iter_max is the number of iterations in the reference trajectory
"""
    dataframe_attributes(results, ref_iter_max)

Calculate and consolidate graph metrics for each iteration of graph trajectories.

For each graph trajectory in `results` and each iteration within that trajectory, 
this function computes various graph metrics and stores them in a format suitable 
for DataFrame construction.

# Arguments
- `results`: Vector of graph trajectories, where each trajectory contains graph states at different iterations
- `ref_iter_max`: Integer specifying the number of iterations in the reference trajectory

# Returns
Vector of dictionaries, where each dictionary contains metrics for a specific iteration of a trajectory:
- `:id`: Trajectory identifier
- `:iter`: Iteration number (adjusted for control trajectories based on steps_from_end)
- `:p_force_largest`: Probability of forcing largest component selection
- `:n_nodes_to_merge`: Number of nodes to merge in each iteration
- `:steps_from_end`: Steps from end of reference trajectory (nothing for reference trajectory)
- `:merge_style`: Style of merge operation used
- `:rng_seed`: Random number generator seed used
- `:nv_of_gs_largest_by_iteration`: Number of vertices in largest component
- `:ne_of_gs_largest_by_iteration`: Number of edges in largest component
- `:mean_degree_of_gs_largest_by_iteration`: Mean degree of largest component
- `:spectral_gap_of_gs_largest_by_iteration`: Spectral gap of largest component

# Example
```julia
reference = AssemblingGraphs.join_iteratively_sweep(iterations=25)

metrics = dataframe_attributes(reference, reference[1].iterations)

df = DataFrame(metrics)
```
"""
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
    rng_seed = [i for i in 3121:4122],
    merge_style=[:unconstrained,:geq, 1:3]
    )

# For convenience set the reference trajectory to have a unique id
reference[1].id = 0

# Add data from the reference trajectory to the beginning of each control trajectory in the sweep
# This allows data plotted to start exactly at the point of the reference trajectory instead of appearing offset
add_tminus_one_iteration_to_control_data!(reference, sweep)

# Generate metrics 
reference_attributes = dataframe_attributes(reference, reference[1].iterations)
sweep_attributes = dataframe_attributes(sweep, reference[1].iterations)
        
# Create dataframe of both reference and sweep attributes
df = vcat(DataFrame(reference_attributes),DataFrame(sweep_attributes))

# Write to csv, replacing nothing values (which can't be written) with missing
CSV.write("contingency_sweep.csv", something.(df, missing))