using Graphs, AssemblingGraphs
using DataFrames, CSV

file_name = "execution_log.txt"

files = Vector{String}()
assembly = Vector{Integer}()
completed = Vector{Bool}()

all_lines = readlines(file_name)
while length(all_lines) > 1
    this_line = popfirst!(all_lines)
    println("this_line: ", this_line)
    if occursin("Processing", this_line)
        graph_file = split(this_line)[end]
        # push!(files, graph_file)
        next_line = popfirst!(all_lines)
        println("next_line: ", next_line)

        if occursin("Captured interrupt", next_line)
            calc_completed = false
            next_line = popfirst!(all_lines)
            #deadline = popfirst!(all_lines)
            println("new next_line: ", this_line)
            #println("dead_line: ", deadline)
        else
            calc_completed = true
        end

        if !occursin("Timeout", next_line)
            ai = parse(Int64, next_line)
            push!(assembly, ai)
            push!(files, graph_file)
            push!(completed, calc_completed)
            if calc_completed == false
                deadline = popfirst!(all_lines)
                println("dead_line: ", deadline)
            end
            println(ai, calc_completed, graph_file)
        end
    end
end

this_data = DataFrame(assembly=assembly, filename=files, completed=completed)
CSV.write("parsed_assembly_data.csv", this_data)