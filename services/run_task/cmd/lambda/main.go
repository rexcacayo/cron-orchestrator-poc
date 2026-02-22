package main

import (
	"context"
	"encoding/json"
	"errors"
	"os"

	"github.com/aws/aws-lambda-go/lambda"

	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/config"
	svclambda "github.com/aws/aws-sdk-go-v2/service/lambda"
	"github.com/aws/aws-sdk-go-v2/service/lambda/types"
)

type Input struct {
	TenantID  string         `json:"tenantId"`
	TaskID    string         `json:"taskId"`
	Enabled   bool           `json:"enabled"`
	Target    map[string]any `json:"target"`
	TaskInput map[string]any `json:"input"`
}

func handler(ctx context.Context, in Input) (map[string]any, error) {
	if in.TenantID == "" || in.TaskID == "" {
		return nil, errors.New("tenantId and taskId are required")
	}
	if !in.Enabled {
		return map[string]any{
			"skipped":  true,
			"reason":   "task disabled",
			"tenantId": in.TenantID,
			"taskId":   in.TaskID,
		}, nil
	}

	targetType, _ := in.Target["type"].(string)
	if targetType == "" {
		return nil, errors.New("target.type is required")
	}

	switch targetType {
	case "lambda":
		lambdaName, _ := in.Target["lambdaName"].(string)
		if lambdaName == "" {
			return nil, errors.New("target.lambdaName is required when target.type=lambda")
		}

		endpoint := os.Getenv("AWS_ENDPOINT_URL") // ej: http://127.0.0.1:4566
		cfg, err := config.LoadDefaultConfig(ctx)
		if err != nil {
			return nil, err
		}

		client := svclambda.NewFromConfig(cfg, func(o *svclambda.Options) {
			if endpoint != "" {
				o.BaseEndpoint = aws.String(endpoint)
			}
		})

		payloadBytes, err := json.Marshal(in.TaskInput)
		if err != nil {
			return nil, err
		}

		out, err := client.Invoke(ctx, &svclambda.InvokeInput{
			FunctionName:   aws.String(lambdaName),
			Payload:        payloadBytes,
			InvocationType: types.InvocationTypeRequestResponse,
		})
		if err != nil {
			return nil, err
		}

		// Si la lambda destino devolvió error lógico, forzamos fallo (para retry/catch)
		if out.FunctionError != nil && *out.FunctionError != "" {
			return nil, errors.New("target lambda failed: " + *out.FunctionError + " - " + string(out.Payload))
		}

		// --- CAMBIO: parsear JSON si es posible ---
		var parsed any
		if len(out.Payload) > 0 && json.Valid(out.Payload) {
			if err := json.Unmarshal(out.Payload, &parsed); err != nil {
				// Si por alguna razón falla el unmarshal, lo tratamos como texto
				parsed = nil
			}
		}

		resp := map[string]any{
			"ok":       true,
			"tenantId": in.TenantID,
			"taskId":   in.TaskID,
			"target":   lambdaName,
		}

		if parsed != nil {
			resp["result"] = parsed
		} else {
			// fallback: si no es JSON, lo devolvemos como texto
			resp["resultText"] = string(out.Payload)
		}

		return resp, nil

	default:
		return nil, errors.New("unsupported target.type: " + targetType)
	}
}

func main() { lambda.Start(handler) }
