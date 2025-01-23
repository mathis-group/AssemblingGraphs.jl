# AssemblingGraphs.jl

Generative Model of Graphs via AT

# Build docs
`$ julia --project docs/make.jl`

View by opening the html file.

# Outline of basic algorithm

Suppose you want to generate a graph of N nodes.

One way you can do this is via a generative process inpsired by assembly theory.

## Pseudo code
```
def gen_graph(N, seed=None):
    # Seed is a list of network objects that can be combined to form a larger network
    if not seed:
        seed = ... # Make a simple network, probably just 2 nodes connected by 1 edge, but possibly something else
    max_size = max([size(g) for g in seed]) # here size is the number of nodes in the graph g

    while max_size < N:

        # Pick two different elements of seed (possibly the same element)
        left = random member of seed
        right = random member of seed

        # Determine how many nodes to join on (start with just picking 1 node randomly)
        left_node = random node in left 
        right_node = random node in right

        # Join left and right on the chosen nodes
        new_g = combine left and right

        seed.append(new_g)

    seed = sorted(seed, lambda x:size(x))

    return seed[0]
```

## Make slightly smarter
```
def gen_graph(N, beta, seed=None):
    # Seed is a list of network objects that can be combined to form a larger network
    if not seed:
        seed = ... # Make a simple network, probably just 2 nodes connected by 1 edge, but possibly something else
    max_size = max([size(g) for g in seed]) # here size is the number of nodes in the graph g

    while max_size < N:

        # Pick two different elements of seed (possibly the same element)
        left = random member of seed
        right = random member of seed

        # Determine how many nodes to join on (start with just picking 1 node randomly)
        n_nodes = np.random.poisson(beta or something)

        # Join left and right on the chosen nodes
        new_g = combine left and right

        seed.append(new_g)

    seed = sorted(seed, lambda x:size(x))

    return seed[0]
```
