import express from "express";
import {
  getUsers,
  getUser,
  editUser,
  removeUser,
} from "../controllers/userController.js";
import { verifyToken } from "../middleware/authMiddleware.js";

const router = express.Router();

router.get("/", verifyToken, getUsers);
router.get("/:id", verifyToken, getUser);
router.put("/:id", verifyToken, editUser);
router.delete("/:id", verifyToken, removeUser);

export default router;
