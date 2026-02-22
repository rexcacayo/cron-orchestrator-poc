package main

import (
	"context"

	"github.com/aws/aws-lambda-go/lambda"
)

type Input struct {
	TaskID   string `json:"taskId"`
	TenantID string `json:"tenantId"`
	Error    any    `json:"error"`
}

func handler(ctx context.Context, in Input) (map[string]any, error) {
	// MVP: solo “ack”; luego publicaremos a SNS
	return map[string]any{"notified": true}, nil
}

func main() { lambda.Start(handler) }
