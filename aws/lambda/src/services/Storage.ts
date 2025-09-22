import { DynamoDBClient } from "@aws-sdk/client-dynamodb";
import { DynamoDBDocumentClient, PutCommand, GetCommand, DeleteCommand, QueryCommand, ScanCommand } from "@aws-sdk/lib-dynamodb";

class DynamoDBStorage {
    private docClient: DynamoDBDocumentClient;
    private dynamoClient: DynamoDBClient;
    private tableName: string;
    private primaryKey: string;
    private sortKey: string;

    constructor(tableName: string, primaryKey: string, sortKey: string) {
        this.dynamoClient = new DynamoDBClient({ region: process.env.AWS_REGION || 'us-east-1' });
        this.docClient = DynamoDBDocumentClient.from(this.dynamoClient);
        this.tableName = tableName;
        this.primaryKey = primaryKey;
        this.sortKey = sortKey;
    }


    async createEntity(primaryKey: string, sortKey: string, data?: any): Promise<any> {
        
        const item = {
            [this.primaryKey]: primaryKey,
            [this.sortKey]: sortKey,
            ...data
        };

        const command = new PutCommand({
            TableName: this.tableName,
            Item: item,
            ConditionExpression: `attribute_not_exists(${this.primaryKey}) AND attribute_not_exists(${this.sortKey})`
        });

        await this.docClient.send(command);
        return item;
    }

    async upsertEntity(primaryKey: string, sortKey: string, data?: any): Promise<any> {
        
        const item = {
            [this.primaryKey]: primaryKey,
            [this.sortKey]: sortKey,
            ...data
        };

        const command = new PutCommand({
            TableName: this.tableName,
            Item: item
        });

        await this.docClient.send(command);
        return item;
    }

    async updateEntity(entity: any): Promise<any> {
        
        const command = new PutCommand({
            TableName: this.tableName,
            Item: entity
        });

        await this.docClient.send(command);
        return entity;
    }

    async getEntity(primaryKey: string, sortKey: string): Promise<any> {
        
        const command = new GetCommand({
            TableName: this.tableName,
            Key: {
                [this.primaryKey]: primaryKey,
                [this.sortKey]: sortKey
            }
        });

        const result = await this.docClient.send(command);
        return result.Item;
    }

    async deleteEntity(entity: any): Promise<void> {
        
        const command = new DeleteCommand({
            TableName: this.tableName,
            Key: {
                [this.primaryKey]: entity[this.primaryKey],
                [this.sortKey]: entity[this.sortKey]
            }
        });

        await this.docClient.send(command);
    }

    async query(keyConditionExpression: string, expressionAttributeValues: any): Promise<any[]> {
        
        const command = new QueryCommand({
            TableName: this.tableName,
            KeyConditionExpression: keyConditionExpression,
            ExpressionAttributeValues: expressionAttributeValues
        });

        const result = await this.docClient.send(command);
        return result.Items || [];
    }
}

export const magicCodeTableStorage = new DynamoDBStorage(process.env.MAGIC_CODE_TABLE_NAME || "MagicCode", "email", "code");
export const userTableStorage = new DynamoDBStorage(process.env.USER_TABLE_NAME || "User", "email", "id");
