import swaggerJsDoc from "swagger-jsdoc";

const swaggerOptions = {
  definition: {
    openapi: "3.0.0",
    info: {
      title: "Taxi Booking API 🚖",
      version: "1.0.0",
      description: "Backend API for Taxi Booking App (Flutter + Express + PostgreSQL)",
      contact: {
        name: "Your Name",
        email: "you@example.com",
      },
    },
    servers: [
      {
        url: "http://localhost:5000",
        description: "Local server",
      },
    ],
  },
  apis: ["./routes/*.js"], // Path to the API docs
};

export const swaggerSpecs = swaggerJsDoc(swaggerOptions);
