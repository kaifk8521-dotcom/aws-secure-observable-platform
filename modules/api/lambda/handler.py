"""CRUD handler for the users API (API Gateway HTTP API, payload format 2.0)."""
import json
import logging
import os

import boto3
from botocore.exceptions import ClientError

logger = logging.getLogger()
logger.setLevel(logging.INFO)

TABLE_NAME = os.environ["TABLE_NAME"]
table = boto3.resource("dynamodb").Table(TABLE_NAME)


def response(status, payload):
    return {
        "statusCode": status,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(payload, default=str),
    }


def parse_body(event):
    try:
        body = json.loads(event.get("body") or "{}")
    except json.JSONDecodeError:
        return None
    return body if isinstance(body, dict) else None


def lambda_handler(event, context):
    method = event["requestContext"]["http"]["method"]
    params = event.get("queryStringParameters") or {}
    logger.info("method=%s params=%s", method, list(params.keys()))

    try:
        if method == "POST":
            body = parse_body(event)
            if not body or "id" not in body:
                return response(400, {"error": "JSON body with an 'id' field is required"})
            table.put_item(Item=body, ConditionExpression="attribute_not_exists(id)")
            return response(201, {"message": "User created", "id": body["id"]})

        if method == "GET":
            user_id = params.get("id")
            if not user_id:
                items = table.scan(Limit=25).get("Items", [])
                return response(200, {"items": items})
            item = table.get_item(Key={"id": user_id}).get("Item")
            if not item:
                return response(404, {"error": "User not found"})
            return response(200, item)

        if method == "PUT":
            body = parse_body(event)
            if not body or "id" not in body or "info" not in body:
                return response(400, {"error": "JSON body with 'id' and 'info' is required"})
            table.update_item(
                Key={"id": body["id"]},
                UpdateExpression="SET #i = :i",
                ExpressionAttributeNames={"#i": "info"},
                ExpressionAttributeValues={":i": body["info"]},
                ConditionExpression="attribute_exists(id)",
            )
            return response(200, {"message": "User updated", "id": body["id"]})

        if method == "DELETE":
            user_id = params.get("id")
            if not user_id:
                return response(400, {"error": "'id' query parameter is required"})
            table.delete_item(Key={"id": user_id})
            return response(200, {"message": "User deleted", "id": user_id})

        return response(405, {"error": "Method not allowed"})

    except ClientError as err:
        code = err.response["Error"]["Code"]
        if code == "ConditionalCheckFailedException":
            status = 409 if method == "POST" else 404
            return response(status, {"error": "Conflict: user already exists" if method == "POST" else "User not found"})
        logger.exception("DynamoDB error")
        return response(500, {"error": "Internal server error"})
