using Pkg
Pkg.activate(".")
include("utils/Analysis.jl")
using AssemblingGraphs
using Graphs
using DataFrames
using CSV

result = Analysis.join_iteratively_sweep(
    gs=[[path_graph(2), path_graph(3)]],
    n_nodes_to_merge=[1:1, 1:2, 1:3, 1:4, 1:5, 1:6],
    p_force_largest=[0, 0.5, 0.75, 1],
    iterations=25,
    rng_seed=[i for i in 3121:3145],
    time_sweep=false)

# Create DataFrame from the calculated measures
df_measures = DataFrame(Analysis.calculate_common_measures(result))
# Filter to only keep iteration 25 for each id
# df_filtered = filter(row -> row.iter == 25, df_measures)
# Get the last value of the range on the number of nodes to merge
df_measures[!, :m_nodes_to_merge] = last.(df_measures[!, :n_nodes_to_merge])

CSV.write("size_trajectory_data.csv", df_measures)

##########################################################################
## Experiment 2
##########################################################################

# result = AssemblingGraphs.join_iteratively_sweep(
#     gs=[[path_graph(2), path_graph(3)]],
#     n_nodes_to_merge=[1:1, 1:2, 1:3, 1:4],
#     p_force_largest=[0, 0.5, 0.75, 1],
#     iterations=25,
#     rng_seed=[i for i in 3101:3145],
#     time_sweep=false)

# # Create DataFrame from the calculated measures
# df_measures = DataFrame(AssemblingGraphs.calculate_last_iteration_distributions(result))
# # Filter to only keep iteration 25 for each id
# # df_filtered = filter(row -> row.iter == 25, df_measures)
# # Get the last value of the range on the number of nodes to merge
# df_measures[!, :m_nodes_to_merge] = last.(df_measures[!, :n_nodes_to_merge])

# CSV.write("size_end_state_data.csv", df_measures)