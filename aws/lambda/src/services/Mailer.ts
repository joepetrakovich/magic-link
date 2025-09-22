import { SESClient, SendEmailCommand } from "@aws-sdk/client-ses";

export interface Recipient { address: string; displayName: string };

export const sendEmail = async (from: string, subject: string, plainText: string, recipient: Recipient): Promise<any> => {
    const client = new SESClient({ region: process.env.AWS_REGION || 'us-east-1' });
    
    const command = new SendEmailCommand({
        Source: from,
        Destination: {
            ToAddresses: [recipient.address]
        },
        Message: {
            Subject: {
                Data: subject,
                Charset: 'UTF-8'
            },
            Body: {
                Text: {
                    Data: plainText,
                    Charset: 'UTF-8'
                }
            }
        }
    });

    const response = await client.send(command);
    return response;
};
