#!/usr/bin/env bash
set -euo pipefail
PANN_DIR="$(pwd)/panns_data"
mkdir -p "$PANN_DIR"
LABEL_URL="http://storage.googleapis.com/us_audioset/youtube_corpus/v1/csv/class_labels_indices.csv"
echo "Downloading class labels from $LABEL_URL..."
curl -fsSL "$LABEL_URL" -o "$PANN_DIR/class_labels_indices.csv"
echo "Downloaded PANNs labels to $PANN_DIR"
