from flask import Flask, render_template, jsonify, request
import networkx as nx
import json

app = Flask(__name__)

# Initialize the graph
G = nx.Graph()
G.add_edge(1, 2)

# Save initial state
initial_state = json.dumps({
    "nodes": [{"id": 1}, {"id": 2}],
    "links": [{"source": 1, "target": 2}]
})

# Global counter for node merges
node_merge_count = 0

# Function to convert NetworkX graph to JSON
def graph_to_json(graph):
    data = {
        "nodes": [{"id": n} for n in graph.nodes()],
        "links": [{"source": u, "target": v} for u, v in graph.edges()]
    }
    return data

@app.route('/')
def index():
    return render_template('index.html')

@app.route('/graph')
def get_graph():
    return jsonify(graph_to_json(G))

@app.route('/add_node', methods=['POST'])
def add_node():
    global G
    node = max(G.nodes()) + 1 if G.nodes() else 1
    G.add_node(node)
    return jsonify(graph_to_json(G))

@app.route('/add_edge', methods=['POST'])
def add_edge():
    global G
    data = request.get_json()
    source = data['source']
    target = data['target']
    G.add_edge(source, target)
    return jsonify(graph_to_json(G))

@app.route('/merge_nodes', methods=['POST'])
def merge_nodes():
    global G, node_merge_count
    data = request.get_json()
    nodeA = data['nodeA']
    nodeB = data['nodeB']
    
    # Redirect all edges from nodeB to nodeA and remove nodeB
    edges = list(G.edges(nodeB))
    for edge in edges:
        if edge[0] == nodeB:
            G.add_edge(nodeA, edge[1])
        else:
            G.add_edge(nodeA, edge[0])
    G.remove_node(nodeB)

    # Increment the node merge counter
    node_merge_count += 1
    
    return jsonify(graph_to_json(G))

@app.route('/reset', methods=['POST'])
def reset():
    global G, node_merge_count, initial_state
    G.clear()
    initial_data = json.loads(initial_state)
    for node in initial_data['nodes']:
        G.add_node(node['id'])
    for link in initial_data['links']:
        G.add_edge(link['source'], link['target'])

    # Reset the node merge counter
    node_merge_count = 0

    return jsonify(graph_to_json(G))

@app.route('/add_two_nodes', methods=['POST'])
def add_two_nodes():
    global G
    # Determine new node IDs
    node_ids = list(G.nodes)
    new_node1 = max(node_ids) + 1 if node_ids else 1
    new_node2 = new_node1 + 1

    # Add new nodes and edge
    G.add_node(new_node1)
    G.add_node(new_node2)
    G.add_edge(new_node1, new_node2)
    
    return jsonify(graph_to_json(G))

@app.route('/copy_largest', methods=['POST'])
def copy_largest():
    global G
    # Determine new node IDs
    node_ids = list(G.nodes)
    first_new_node = max(node_ids) + 1

    # make a new graph identical to the largest subgraph in G
    largest_cc = max(nx.connected_components(G), key=len)
    largest_cc_subgraph = G.subgraph(largest_cc)
    largest_cc_subgraph = nx.relabel_nodes(largest_cc_subgraph, {old_node:first_new_node+i for i, old_node in enumerate(largest_cc_subgraph)})

    # Add new nodes and edge
    G.update(edges=largest_cc_subgraph.edges, nodes=largest_cc_subgraph.nodes)
    
    return jsonify(graph_to_json(G))

# Function to calculate graph properties
def graph_properties(graph):
    num_nodes = graph.number_of_nodes()
    num_edges = graph.number_of_edges()
    clustering_coefficient = nx.average_clustering(graph)
    degrees = [degree for node, degree in graph.degree()]
    mean_degree = sum(degrees) / len(degrees) if degrees else 0
    
    return {
        "num_nodes": num_nodes,
        "num_edges": num_edges,
        "clustering_coefficient": clustering_coefficient,
        "mean_degree": mean_degree,
    }

@app.route('/properties')
def get_properties():
    global G, node_merge_count
    largest_cc_nodes = max(nx.connected_components(G), key=len)
    largest_cc_subgraph = G.subgraph(largest_cc_nodes)
    properties = {
        "graph": graph_properties(G),
        "largest_component": graph_properties(largest_cc_subgraph),
        "node_merges": node_merge_count
    }
    return jsonify(properties)

if __name__ == '__main__':
    app.run(debug=True)

    
