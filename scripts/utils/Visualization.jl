# ext/Visualization.jl
module Visualization # Should be same name as the file (just like a normal package)

using AssemblingGraphs
using Graphs
using Plots
using GraphRecipes
using NetworkLayout
using GeometryBasics: Point2
using Statistics: mean

export plot_sequence,
    plot_sequence_example,
    compute_reference_positions

"""
    FixedLayout{T}
Type-stable container for 2D node coordinates.
"""
struct FixedLayout{T<:AbstractFloat}
    coords::Matrix{T}
end

"""
    points_to_matrix(points::Vector{Point2{T}}) where T
Convert Vector{Point2} to 2×n coordinate Matrix efficiently.
"""
function points_to_matrix(points::Vector{Point2{T}}) where T
    n = length(points)
    coords = Matrix{T}(undef, 2, n)
    @inbounds for i in 1:n
        coords[1,i] = points[i][1]
        coords[2,i] = points[i][2]
    end
    coords
end

"""
    compute_reference_positions(graphs)
Generate stable positions using largest graph as reference.
"""
function compute_reference_positions(graphs::Vector{<:AbstractGraph})
    ref_graph = graphs[argmax(nv.(graphs))]
    
    # Convert Point2 vector to coordinate matrix
    pos = points_to_matrix(spring(ref_graph))
    
    # Normalize via broadcasting
    pos .-= mean(pos; dims=2)
    pos .*= 2/maximum(maximum(abs, pos))
    
    FixedLayout(pos)
end

"""
    plot_sequence(graphs, layout; kwargs...)
Plot graphs maintaining node positions from reference layout.
"""
function plot_sequence(
    graphs::Vector{G}, 
    layout::FixedLayout{T};
    nodeshape::Symbol = :circle,
    nodecolor::Symbol = :lightblue,
    edgecolor::Symbol = :grey,
    show_labels::Bool = true,
    markersize::Real = 1
) where {G<:AbstractGraph, T<:AbstractFloat}
    
    n = length(graphs)
    ncols = 4# ceil(Int, √n)
    nrows = 3#ceil(Int, (n + ncols - 1) ÷ ncols)
    
    plots = map(graphs) do g
        nv_g = nv(g)
        pos = view(layout.coords, :, 1:nv_g)
        
        # Calculate plot limits with padding
        xmin, xmax = extrema(pos[1, :])
        ymin, ymax = extrema(pos[2, :])
        padding = 0.2 * max(xmax - xmin, ymax - ymin)
        
        graphplot(g;
            x = pos[1, :],
            y = pos[2, :],
            nodeshape,
            nodecolor,
            edgecolor,
            markersize,
            names = show_labels ? (1:nv_g) : "",
            curves = false,
            axis = nothing,
            grid = false,
            framestyle = :none,
            xlims = (xmin - padding, xmax + padding),
            ylims = (ymin - padding, ymax + padding)
        )
    end
    
    Plots.plot(plots...;
        layout = (nrows, ncols),
        legend = false,
        size = (200ncols, 200nrows),
        margin = 0Plots.px,  # Explicit margin control
        link = :all  # Link axes across subplots
    )
end

function plot_sequence_example()
    # Example usage
    g1 = path_graph(3)
    g2 = path_graph(4)
    g3 = cycle_graph(4)
    graphs = [g1, g2, g3]

    layout = compute_reference_positions(graphs)
    plot_sequence(graphs, layout)
end

end # module