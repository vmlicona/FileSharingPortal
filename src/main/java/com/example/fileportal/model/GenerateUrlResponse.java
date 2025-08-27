package com.example.fileportal.model;

import lombok.Data;

@Data
public class GenerateUrlResponse {
    private String fileId;
    private String url; // Can be upload or download URL
    private String message;
}