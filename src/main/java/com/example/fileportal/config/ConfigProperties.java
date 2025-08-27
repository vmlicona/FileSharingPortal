package com.example.fileportal.config;

import lombok.Getter;
import org.apache.commons.configuration.ConfigurationException;
import org.apache.commons.configuration.PropertiesConfiguration;

@Getter
public class ConfigProperties {

    private static ConfigProperties instance;
    private final PropertiesConfiguration config;

    // AWS Configuration
    private final String bucketName;
    private final String tableName;

    // URL Expiration Settings
    private final int uploadUrlExpirationMinutes;
    private final int downloadUrlExpirationMinutes;
    private final int fileMetadataExpirationDays;

    // Application Settings
    private final String appName;
    private final String appVersion;

    private ConfigProperties() {
        try {
            // Load the properties file from classpath
            this.config = new PropertiesConfiguration("application.properties");
            
            // AWS Configuration
            this.bucketName = config.getString("aws.bucket.name");
            this.tableName = config.getString("aws.dynamodb.table.name");
            
            // URL Expiration Settings
            this.uploadUrlExpirationMinutes = config.getInt("upload.url.expiration.minutes");
            this.downloadUrlExpirationMinutes = config.getInt("download.url.expiration.minutes");
            this.fileMetadataExpirationDays = config.getInt("file.metadata.expiration.days");
            
            // Application Settings
            this.appName = config.getString("app.name");
            this.appVersion = config.getString("app.version");
            
        } catch (ConfigurationException e) {
            throw new RuntimeException("Failed to load configuration properties", e);
        }
    }

    public static synchronized ConfigProperties getInstance() {
        if (instance == null) {
            instance = new ConfigProperties();
        }
        return instance;
    }

    // Helper method to get any property by key
    public String getProperty(String key) {
        return config.getString(key);
    }

    public String getProperty(String key, String defaultValue) {
        return config.getString(key, defaultValue);
    }
}