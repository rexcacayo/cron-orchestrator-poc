package main

import (
	"context"
	"encoding/json"
	"os"

	"github.com/aws/aws-lambda-go/lambda"
	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/config"
	"github.com/aws/aws-sdk-go-v2/service/sfn"
)

type Input struct {
	TenantID string `json:"tenantId"`
	TaskID   string `json:"taskId"`
}

func handler(ctx context.Context, in Input) (map[string]any, error) {
	if in.TenantID == "" || in.TaskID == "" {
		return nil, errorString("tenantId and taskId are required")
	}

	sfnArn := os.Getenv("SFN_ARN")
	if sfnArn == "" {
		return nil, errorString("SFN_ARN env var is required")
	}

	endpoint := os.Getenv("AWS_ENDPOINT_URL") // ej: http://127.0.0.1:4566

	cfg, err := config.LoadDefaultConfig(ctx)
	if err != nil {
		return nil, err
	}

	client := sfn.NewFromConfig(cfg, func(o *sfn.Options) {
		if endpoint != "" {
			o.BaseEndpoint = aws.String(endpoint)
		}
	})

	payloadBytes, _ := json.Marshal(map[string]string{
		"tenantId": in.TenantID,
		"taskId":   in.TaskID,
	})
	payload := string(payloadBytes)

	out, err := client.StartExecution(ctx, &sfn.StartExecutionInput{
		StateMachineArn: aws.String(sfnArn),
		Input:           aws.String(payload),
	})
	if err != nil {
		return nil, err
	}

	return map[string]any{
		"started":      true,
		"executionArn": aws.ToString(out.ExecutionArn),
	}, nil
}

type errorString string

func (e errorString) Error() string { return string(e) }

func main() { lambda.Start(handler) }
