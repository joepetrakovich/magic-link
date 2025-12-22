import { APIGatewayProxyEvent, APIGatewayProxyResult, Context } from 'aws-lambda';
import { randomBytes } from "node:crypto";
import { magicCodeTableStorage } from "../services/Storage.js";
import { fiveMinutesFromNow } from "../services/Utils.js";
import { sendEmail } from "../services/Mailer.js";

export const handler = async (
    event: APIGatewayProxyEvent,
    context: Context
): Promise<APIGatewayProxyResult> => {
    console.log(`Lambda function processed request for path "${event.path}"`);

    let email = event.queryStringParameters?.email!!;
    email = email.toLowerCase();
    
    const code = Array.from({ length: 6 }, () => {
        const randomByte = randomBytes(1)[0];
        const randomValue = randomByte % 36;
        return randomValue.toString(36);
    }).join('').toLowerCase();
    
    await magicCodeTableStorage.upsertEntity(email, code, { validUntil: fiveMinutesFromNow() });

    let readableCode = code.toUpperCase();
        
    await sendEmail(
        process.env["NOREPLY_EMAIL"] || "",
        `Magic login code: ${readableCode}`, 
        `Your email login code is ${readableCode}.`, 
        { address: email, displayName: email }
    );

    return {
        statusCode: 200,
        headers: {'Access-Control-Allow-Origin': '*'},
        body: JSON.stringify({ message: 'ok' })
    };
};
