package main

import (
	"context"
	"encoding/json"
	"errors"
	"os"

	"github.com/aws/aws-lambda-go/lambda"

	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/config"
	"github.com/aws/aws-sdk-go-v2/feature/dynamodb/attributevalue"
	"github.com/aws/aws-sdk-go-v2/service/dynamodb"
	"github.com/aws/aws-sdk-go-v2/service/dynamodb/types"
)

type Input struct {
	TenantID string `json:"tenantId"`
	TaskID   string `json:"taskId"`
}

type TaskItem struct {
	PK       string         `dynamodbav:"PK"`
	SK       string         `dynamodbav:"SK"`
	TenantID string         `dynamodbav:"tenantId"`
	TaskID   string         `dynamodbav:"taskId"`
	Enabled  bool           `dynamodbav:"enabled"`
	Target   map[string]any `dynamodbav:"target"`
	Input    map[string]any `dynamodbav:"input"`
}

func handler(ctx context.Context, in Input) (map[string]any, error) {
	if in.TenantID == "" || in.TaskID == "" {
		return nil, errors.New("tenantId and taskId are required")
	}

	table := os.Getenv("TABLE_NAME")
	if table == "" {
		return nil, errors.New("TABLE_NAME env var is required")
	}

	endpoint := os.Getenv("AWS_ENDPOINT_URL") // ej: http://127.0.0.1:4566

	cfg, err := config.LoadDefaultConfig(ctx)
	if err != nil {
		return nil, err
	}

	ddb := dynamodb.NewFromConfig(cfg, func(o *dynamodb.Options) {
		if endpoint != "" {
			o.BaseEndpoint = aws.String(endpoint)
		}
	})

	pk := "TENANT#" + in.TenantID
	sk := "TASK#" + in.TaskID

	out, err := ddb.GetItem(ctx, &dynamodb.GetItemInput{
		TableName: aws.String(table),
		Key: map[string]types.AttributeValue{
			"PK": &types.AttributeValueMemberS{Value: pk},
			"SK": &types.AttributeValueMemberS{Value: sk},
		},
		ConsistentRead: aws.Bool(true),
	})
	if err != nil {
		return nil, err
	}
	if out.Item == nil {
		return nil, errors.New("task not found")
	}

	var item TaskItem
	if err := attributevalue.UnmarshalMap(out.Item, &item); err != nil {
		return nil, err
	}

	resp := map[string]any{
		"tenantId": item.TenantID,
		"taskId":   item.TaskID,
		"target":   item.Target,
		"input":    item.Input,
		"enabled":  item.Enabled,
	}

	if !item.Enabled {
		return map[string]any{
			"tenantId": item.TenantID,
			"taskId":   item.TaskID,
			"skipped":  true,
			"reason":   "task disabled",
		}, nil
	}

	if resp["target"] == nil {
		resp["target"] = map[string]any{}
	}
	if resp["input"] == nil {
		resp["input"] = map[string]any{}
	}

	_, _ = json.Marshal(resp)
	return resp, nil
}

func main() { lambda.Start(handler) }
