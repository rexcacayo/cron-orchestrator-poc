package main

import (
	"context"
	"encoding/json"
	"log"
	"os"
	"strings"
	"time"

	"github.com/aws/aws-lambda-go/events"
	"github.com/aws/aws-lambda-go/lambda"
	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/config"
	"github.com/aws/aws-sdk-go-v2/service/dynamodb"
	"github.com/aws/aws-sdk-go-v2/service/dynamodb/types"
	"github.com/aws/aws-sdk-go-v2/service/sfn"
)

type TaskUpsertRequest struct {
	TenantID string                 `json:"tenantId"`
	TaskID   string                 `json:"taskId"`
	Input    map[string]interface{} `json:"input,omitempty"`
}

func jsonResp(status int, body any) (events.APIGatewayProxyResponse, error) {
	b, _ := json.Marshal(body)
	return events.APIGatewayProxyResponse{
		StatusCode: status,
		Headers: map[string]string{
			"Content-Type":                 "application/json",
			"Access-Control-Allow-Origin":  "*",
			"Access-Control-Allow-Methods": "GET,POST,OPTIONS",
			"Access-Control-Allow-Headers": "Content-Type,Authorization",
		},
		Body: string(b),
	}, nil
}

type ExecuteRequest struct {
	TenantID string `json:"tenantId"`
	TaskID   string `json:"taskId"`
}

func startExecution(ctx context.Context, tenantId, taskId string) (string, error) {
	sfnArn := os.Getenv("SFN_ARN")
	if sfnArn == "" {
		return "", &apiErr{status: 500, msg: "SFN_ARN is not set"}
	}

	ep := os.Getenv("AWS_ENDPOINT_URL")

	cfg, err := config.LoadDefaultConfig(ctx)
	if err != nil {
		return "", err
	}

	client := sfn.NewFromConfig(cfg, func(o *sfn.Options) {
		if ep != "" {
			o.BaseEndpoint = aws.String(ep)
		}
	})

	input := map[string]string{"tenantId": tenantId, "taskId": taskId}
	b, _ := json.Marshal(input)

	reqCtx, cancel := context.WithTimeout(ctx, 8*time.Second)
	defer cancel()

	out, err := client.StartExecution(reqCtx, &sfn.StartExecutionInput{
		StateMachineArn: aws.String(sfnArn),
		Input:           aws.String(string(b)),
	})
	if err != nil {
		return "", err
	}

	return aws.ToString(out.ExecutionArn), nil
}

type apiErr struct {
	status int
	msg    string
}

func (e *apiErr) Error() string { return e.msg }

type TaskDefinition struct {
	TenantID         string         `json:"tenantId"`
	TaskID           string         `json:"taskId"`
	TargetType       string         `json:"targetType,omitempty"`
	TargetLambdaName string         `json:"targetLambdaName,omitempty"`
	Input            map[string]any `json:"input,omitempty"`
}

func ddbClient(ctx context.Context) (*dynamodb.Client, error) {
	ep := os.Getenv("AWS_ENDPOINT_URL")
	cfg, err := config.LoadDefaultConfig(ctx)
	if err != nil {
		return nil, err
	}
	return dynamodb.NewFromConfig(cfg, func(o *dynamodb.Options) {
		if ep != "" {
			o.BaseEndpoint = aws.String(ep)
		}
	}), nil
}

func pk(tenantId string) string { return "TENANT#" + tenantId }
func sk(taskId string) string   { return "TASK#" + taskId }

func putTask(ctx context.Context, t TaskDefinition) error {
	table := os.Getenv("TABLE_NAME")
	if table == "" {
		return &apiErr{status: 500, msg: "TABLE_NAME is not set"}
	}

	if t.TargetType == "" {
		t.TargetType = "lambda"
	}
	if t.TargetLambdaName == "" {
		t.TargetLambdaName = os.Getenv("DEFAULT_TARGET_LAMBDA")
	}
	if t.TargetLambdaName == "" {
		t.TargetLambdaName = "cron-orchestrator-local-run-task"
	}

	client, err := ddbClient(ctx)
	if err != nil {
		return err
	}

	item := map[string]types.AttributeValue{
		"PK":               &types.AttributeValueMemberS{Value: pk(t.TenantID)},
		"SK":               &types.AttributeValueMemberS{Value: sk(t.TaskID)},
		"tenantId":         &types.AttributeValueMemberS{Value: t.TenantID},
		"taskId":           &types.AttributeValueMemberS{Value: t.TaskID},
		"targetType":       &types.AttributeValueMemberS{Value: t.TargetType},
		"targetLambdaName": &types.AttributeValueMemberS{Value: t.TargetLambdaName},
	}

	if t.Input != nil {
		b, _ := json.Marshal(t.Input)
		item["input"] = &types.AttributeValueMemberS{Value: string(b)}
	}

	_, err = client.PutItem(ctx, &dynamodb.PutItemInput{
		TableName: aws.String(table),
		Item:      item,
	})
	return err
}

func handler(ctx context.Context, req events.APIGatewayProxyRequest) (events.APIGatewayProxyResponse, error) {
	path := req.Path
	method := strings.ToUpper(req.HTTPMethod)

	// Normaliza path (a veces viene vacío)
	if path == "" {
		path = "/"
	}

	log.Printf("api request: method=%s path=%s", method, path)

	// Preflight CORS
	if method == "OPTIONS" {
		return jsonResp(200, map[string]any{"ok": true})
	}

	// Health
	if method == "GET" && path == "/health" {
		return jsonResp(200, map[string]any{
			"ok":      true,
			"service": "cron-orchestrator-api",
			"env":     os.Getenv("APP_PREFIX"),
		})
	}

	// POST /tasks (por ahora solo valida y responde; luego lo conectamos a DynamoDB)
	if method == "POST" && path == "/tasks" {
		var payload TaskDefinition
		if err := json.Unmarshal([]byte(req.Body), &payload); err != nil {
			return jsonResp(400, map[string]any{"ok": false, "error": "invalid_json"})
		}
		if payload.TenantID == "" || payload.TaskID == "" {
			return jsonResp(400, map[string]any{"ok": false, "error": "tenantId_and_taskId_required"})
		}

		if err := putTask(ctx, payload); err != nil {
			log.Printf("putTask error: %v", err)
			return jsonResp(500, map[string]any{"ok": false, "error": "put_task_failed"})
		}

		return jsonResp(200, map[string]any{
			"ok":       true,
			"message":  "task persisted",
			"tenantId": payload.TenantID,
			"taskId":   payload.TaskID,
		})
	}

	if method == "POST" && path == "/execute" {
		var payload ExecuteRequest
		if err := json.Unmarshal([]byte(req.Body), &payload); err != nil {
			return jsonResp(400, map[string]any{"ok": false, "error": "invalid_json"})
		}
		if payload.TenantID == "" || payload.TaskID == "" {
			return jsonResp(400, map[string]any{"ok": false, "error": "tenantId_and_taskId_required"})
		}

		execArn, err := startExecution(ctx, payload.TenantID, payload.TaskID)
		if err != nil {
			if ae, ok := err.(*apiErr); ok {
				return jsonResp(ae.status, map[string]any{"ok": false, "error": ae.msg})
			}
			log.Printf("startExecution error: %v", err)
			return jsonResp(500, map[string]any{"ok": false, "error": "start_execution_failed"})
		}

		return jsonResp(200, map[string]any{
			"ok":           true,
			"executionArn": execArn,
		})
	}

	return jsonResp(404, map[string]any{"ok": false, "error": "not_found"})
}

func main() {
	lambda.Start(handler)
}
