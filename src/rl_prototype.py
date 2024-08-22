import numpy as np
import networkx as nx
from typing import List, Tuple

class GraphBuildingEnv:
    def __init__(self, target_graph: nx.Graph):
        self.target_graph = target_graph
        self.available_graphs = [
            nx.path_graph(2),
            nx.path_graph(3)
        ]
        self.current_graph = nx.Graph()
        self.steps = 0

    def reset(self):
        self.current_graph = nx.Graph()
        self.steps = 0
        return self._get_state()

    def step(self, action: Tuple[int, int, int, int]):
        graph_a_idx, node_a, graph_b_idx, node_b = action
        graph_a = self.available_graphs[graph_a_idx]
        graph_b = self.available_graphs[graph_b_idx]

        new_graph = nx.disjoint_union(graph_a, graph_b)
        node_a_in_new = list(graph_a.nodes())[node_a]
        node_b_in_new = list(graph_b.nodes())[node_b] + graph_a.number_of_nodes()
        new_graph = nx.contracted_nodes(new_graph, node_a_in_new, node_b_in_new)

        self.current_graph = new_graph
        self.available_graphs.append(new_graph)
        self.steps += 1

        done = nx.is_isomorphic(self.current_graph, self.target_graph)
        reward = -1 if not done else 100 - self.steps

        return self._get_state(), reward, done

    def _get_state(self):
        return (self.current_graph.number_of_nodes(), 
                self.current_graph.number_of_edges(), 
                len(self.available_graphs))

class QLearningAgent:
    def __init__(self, max_nodes, max_edges, max_graphs, action_space, env):
        self.q_table = np.zeros((max_nodes, max_edges, max_graphs, action_space))
        self.alpha = 0.1
        self.gamma = 0.99
        self.epsilon = 0.1
        self.env = env

    def get_action(self, state: Tuple[int, int, int]) -> Tuple[int, int, int, int]:
        if np.random.rand() < self.epsilon:
            graph_a_idx = np.random.randint(0, len(self.env.available_graphs))
            graph_b_idx = np.random.randint(0, len(self.env.available_graphs))
            node_a = np.random.randint(0, self.env.available_graphs[graph_a_idx].number_of_nodes())
            node_b = np.random.randint(0, self.env.available_graphs[graph_b_idx].number_of_nodes())
            return (graph_a_idx, node_a, graph_b_idx, node_b)
        else:
            # This part also needs to be updated to reflect the actual action space
            return np.unravel_index(np.argmax(self.q_table[state]), 
                                    (len(self.env.available_graphs), 
                                    max(g.number_of_nodes() for g in self.env.available_graphs),
                                    len(self.env.available_graphs),
                                    max(g.number_of_nodes() for g in self.env.available_graphs)))

    def update(self, state: Tuple[int, int, int], action: Tuple[int, int, int, int], 
               reward: float, next_state: Tuple[int, int, int]):
        current_q = self.q_table[state][action]
        max_next_q = np.max(self.q_table[next_state])
        new_q = (1 - self.alpha) * current_q + self.alpha * (reward + self.gamma * max_next_q)
        self.q_table[state][action] = new_q

def train(env: GraphBuildingEnv, agent: QLearningAgent, episodes: int):
    for episode in range(episodes):
        state = env.reset()
        done = False
        total_reward = 0

        while not done:
            action = agent.get_action(state)
            next_state, reward, done = env.step(action)
            agent.update(state, action, reward, next_state)
            state = next_state
            total_reward += reward

        if episode % 100 == 0:
            print(f"Episode {episode}, Total Reward: {total_reward}, Steps: {env.steps}")

if __name__ == "__main__":
    # Example usage
    target_graph = nx.cycle_graph(4)
    env = GraphBuildingEnv(target_graph)
    # Usage
    max_nodes = 100  # Example maximum number of nodes
    max_edges = 1000  # Example maximum number of edges
    max_graphs = 50  # Example maximum number of available graphs
    action_space = 10000  # As defined before, but this should also be reconsidered

    agent = QLearningAgent(max_nodes, max_edges, max_graphs, action_space, env)
    train(env, agent, 10000)