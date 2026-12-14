# Runs at every sandbox launch.
# Clone the LangGraph sample source (public repo) into the learner's working directory.
# A relaunch onto a warm host still has the previous clone, and git clone into a
# non-empty folder fails, so start from a clean target.
rm -rf diagrid-quickstarts
git clone https://github.com/diagrid-labs/diagrid-quickstarts.git diagrid-quickstarts

# Authenticate to Docker Hub to avoid anonymous pull rate limits.
docker login -u ${DockerUSER} -p ${DockerPAT}

wget -q https://raw.githubusercontent.com/dapr/cli/master/install/install.sh -O - | /bin/bash
dapr init
dapr -v

if [ -n "$(docker ps -f "name=dapr_placement" -f "status=running" -q )" ] && [ -n "$(docker ps -f "name=dapr_scheduler" -f "status=running" -q )" ] && [ -n "$(docker ps -f "name=dapr_redis" -f "status=running" -q )"  ] && [ -n "$(docker ps -f "name=dapr_zipkin" -f "status=running" -q )" ];
then
    echo "The Dapr containers are running! 👍"
else
    dapr uninstall
    dapr init
fi

wget -qO- https://astral.sh/uv/install.sh | sh

# Install project dependencies so the first `uv run` in challenge 3 is instant.
cd diagrid-quickstarts/agents/langgraph && ~/.local/bin/uv sync
