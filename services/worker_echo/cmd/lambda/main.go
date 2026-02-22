package main

import (
	"context"

	"github.com/aws/aws-lambda-go/lambda"
)

func handler(ctx context.Context, in map[string]any) (map[string]any, error) {
	in["worker"] = "echo"
	return in, nil
}

func main() { lambda.Start(handler) }
