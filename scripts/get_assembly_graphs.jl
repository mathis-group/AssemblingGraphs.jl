using AssemblingGraphs, Graphs
using DataFrames, CSV
repeat_sims = 10

gs = [path_graph(2), path_graph(3)]
all_dfs = Vector{DataFrame}()
for i in 1:repeat_sims
    joined_graphs = join_iteratively(gs, [1, 2], join_by=:largest, iterations=25)[3:end]
    fnames = "..\\graph_data\\" .* string.(hash.(joined_graphs)) .* ".txt"
    write_to_assembly_file.(joined_graphs, fnames)
    join_counts = collect(1:length(joined_graphs))
    this_data = DataFrame(filename=fnames, join_counts=join_counts)
    push!(all_dfs, this_data)
end

big_df = vcat(all_dfs...)
CSV.write("graphs_and_joins.csv", big_df)

