import { APIGatewayProxyEvent, APIGatewayProxyResult, Context } from 'aws-lambda';
import { magicCodeTableStorage, userTableStorage } from "../services/Storage.js";
import { createAccessToken, nowISOString } from "../services/Utils.js";
import { randomUUID } from "node:crypto";

export const handler = async (
    event: APIGatewayProxyEvent,
    context: Context
): Promise<APIGatewayProxyResult> => {
    console.log(`Lambda function processed request for path "${event.path}"`);

    let email = event.queryStringParameters?.email!!;
    let code = event.queryStringParameters?.code!!;
    email = email.toLowerCase();
    code = code.toLowerCase();

    // Get the specific entity by partition key and row key
    const entity = await magicCodeTableStorage.getEntity(email, code);
    
    if (!entity) {
        return {
            statusCode: 401,
            headers: {
                'Content-Type': 'application/json',
                'Access-Control-Allow-Origin': '*'
            },
            body: JSON.stringify({ message: "invalid code", error: "invalid_code" })
        };
    }
    
    // Check if it's still valid by comparing validUntil with current time
    const currentTime = nowISOString();
    if (entity.validUntil < currentTime) {
        return {
            statusCode: 401,
            headers: {
                'Content-Type': 'application/json',
                'Access-Control-Allow-Origin': '*'
            },
            body: JSON.stringify({ message: "invalid code", error: "invalid_code" })
        };
    }

    // Delete the used magic code
    await magicCodeTableStorage.deleteEntity(entity);

    let user = await userTableStorage.query(`email = :email`, {
        ':email': email
    });

    if (!user || user.length === 0) {
        const id = randomUUID();
        await userTableStorage.createEntity(email, id, { email, id, created: new Date().toISOString() });
        user = await userTableStorage.query(`email = :email`, {
            ':email': email
        });
    }

    const token = await createAccessToken(user[0]);

    return {
        statusCode: 200,
        headers: {
            'Content-Type': 'application/json',
            'Access-Control-Allow-Origin': '*'
        },
        body: JSON.stringify({ message: "ok", token })
    };
};
