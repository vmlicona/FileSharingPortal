package com.example.fileportal.model;

import lombok.Data;

@Data
public class FileMetadata {
    private String fileId;
    private String originalFileName;
    private Long expiryTime; // Epoch timestamp for TTL
}