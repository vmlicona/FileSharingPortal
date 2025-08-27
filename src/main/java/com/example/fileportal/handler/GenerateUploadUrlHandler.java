package com.example.fileportal.handler;

import com.amazonaws.services.lambda.runtime.Context;
import com.amazonaws.services.lambda.runtime.RequestHandler;
import com.amazonaws.services.lambda.runtime.events.APIGatewayProxyRequestEvent;
import com.amazonaws.services.lambda.runtime.events.APIGatewayProxyResponseEvent;
import com.example.fileportal.config.ConfigProperties;
import com.example.fileportal.model.GenerateUrlRequest;
import com.example.fileportal.model.GenerateUrlResponse;
import com.google.gson.Gson;
import software.amazon.awssdk.services.dynamodb.DynamoDbClient;
import software.amazon.awssdk.services.dynamodb.model.AttributeValue;
import software.amazon.awssdk.services.dynamodb.model.PutItemRequest;
import software.amazon.awssdk.services.s3.presigner.S3Presigner;
import software.amazon.awssdk.services.s3.presigner.model.PresignedPutObjectRequest;
import software.amazon.awssdk.services.s3.presigner.model.PutObjectPresignRequest;
import software.amazon.awssdk.services.s3.model.PutObjectRequest;

import java.net.URL;
import java.time.Duration;
import java.util.HashMap;
import java.util.Map;
import java.util.UUID;

public class GenerateUploadUrlHandler implements RequestHandler<APIGatewayProxyRequestEvent, APIGatewayProxyResponseEvent> {

    private final Gson gson = new Gson();
    private final S3Presigner s3Presigner;
    private final DynamoDbClient dynamoDbClient;
    private final ConfigProperties config;

    public GenerateUploadUrlHandler() {
        this.s3Presigner = S3Presigner.create();
        this.dynamoDbClient = DynamoDbClient.create();
        this.config = ConfigProperties.getInstance();
    }

    @Override
    public APIGatewayProxyResponseEvent handleRequest(APIGatewayProxyRequestEvent request, Context context) {
        APIGatewayProxyResponseEvent response = new APIGatewayProxyResponseEvent();
        response.setHeaders(Map.of(
            "Content-Type", "application/json", 
            "Access-Control-Allow-Origin", "*"
        ));

        try {
            GenerateUrlRequest urlRequest = gson.fromJson(request.getBody(), GenerateUrlRequest.class);
            String fileId = UUID.randomUUID().toString();

            // Generate pre-signed URL for upload using config values
            PutObjectRequest objectRequest = PutObjectRequest.builder()
                    .bucket(config.getBucketName())
                    .key(fileId)
                    .contentType("application/octet-stream")
                    .build();

            PutObjectPresignRequest presignRequest = PutObjectPresignRequest.builder()
                    .signatureDuration(Duration.ofMinutes(config.getUploadUrlExpirationMinutes()))
                    .putObjectRequest(objectRequest)
                    .build();

            PresignedPutObjectRequest presignedRequest = s3Presigner.presignPutObject(presignRequest);
            URL uploadUrl = presignedRequest.url();

            // Save metadata to DynamoDB using config values
            long expiryTime = System.currentTimeMillis() + 
                (config.getFileMetadataExpirationDays() * 24 * 60 * 60 * 1000L);
            
            Map<String, AttributeValue> item = new HashMap<>();
            item.put("fileId", AttributeValue.builder().s(fileId).build());
            item.put("originalFileName", AttributeValue.builder().s(urlRequest.getFileName()).build());
            item.put("expiryTime", AttributeValue.builder().n(String.valueOf(expiryTime)).build());

            PutItemRequest putItemRequest = PutItemRequest.builder()
                    .tableName(config.getTableName())
                    .item(item)
                    .build();

            dynamoDbClient.putItem(putItemRequest);

            // Prepare response
            GenerateUrlResponse responseBody = new GenerateUrlResponse();
            responseBody.setFileId(fileId);
            responseBody.setUrl(uploadUrl.toString());
            responseBody.setMessage(String.format(
                "Upload URL generated successfully. URL expires in %d minutes.",
                config.getUploadUrlExpirationMinutes()
            ));

            response.setStatusCode(200);
            response.setBody(gson.toJson(responseBody));

        } catch (Exception e) {
            context.getLogger().log("Error: " + e.getMessage());
            
            GenerateUrlResponse errorResponse = new GenerateUrlResponse();
            errorResponse.setMessage("Error generating upload URL: " + e.getMessage());
            
            response.setStatusCode(500);
            response.setBody(gson.toJson(errorResponse));
        }
        return response;
    }
}